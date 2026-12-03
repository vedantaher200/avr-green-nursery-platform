import { Router } from 'express';
import { authenticate } from '../../middlewares/auth.middleware';
import { requirePermission, requireRoles } from '../../middlewares/rbac.middleware';
import { asyncHandler, NotFoundError, ValidationError } from '../../middlewares/error.middleware';
import { successResponse } from '../../shared/response';
import { pool } from '../../config/database';
import { z } from 'zod';
import { validate, uuidParam } from '../../middlewares/validate.middleware';
import { auditService } from '../../shared/audit.service';

// ─────────────────────────────────────────────────────────────────────────────
// Reports Module — Business Intelligence, Analytics, Profit/Expense & Exports
// ─────────────────────────────────────────────────────────────────────────────

const DateRangeQuery = z.object({
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  range: z.enum(['today', 'week', 'month', 'year', 'all']).optional(),
  locationId: z.string().uuid().optional(),
});

const ExpenseDto = z.object({
  category: z.string().min(2).max(100),
  description: z.string().min(2).optional(),
  title: z.string().min(2).optional(),
  amount: z.number().positive(),
  expenseDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  locationId: z.string().uuid().optional().nullable(),
}).refine((d) => Boolean(d.description || d.title), {
  message: 'Expense description is required',
});

function formatLocalDate(d: Date): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function resolveDateRange(query: { from?: string; to?: string; range?: string }): { fromDate: string; toDate: string } {
  const now = new Date();
  const toDate = query.to ?? formatLocalDate(now);
  if (query.from) {
    return { fromDate: query.from, toDate };
  }
  const d = new Date(now);
  switch (query.range) {
    case 'today':
      return { fromDate: toDate, toDate };
    case 'week':
      d.setDate(d.getDate() - 7);
      return { fromDate: formatLocalDate(d), toDate };
    case 'year':
      d.setFullYear(d.getFullYear(), 0, 1);
      return { fromDate: formatLocalDate(d), toDate };
    case 'all':
      return { fromDate: '2020-01-01', toDate };
    case 'month':
    default:
      d.setDate(1);
      return { fromDate: formatLocalDate(d), toDate };
  }
}

const router = Router();
router.use(authenticate, requirePermission('reports.view'));

// ── GET /dashboard — owner KPI dashboard snapshot (date-filterable) ───────────
router.get(
  '/dashboard',
  validate({ query: DateRangeQuery }),
  asyncHandler(async (req, res) => {
    const tenantId = req.tenantId;
    if (!tenantId) throw new ValidationError('Tenant context is required');

    const { fromDate, toDate } = resolveDateRange(req.query as any);
    const today = formatLocalDate(new Date());

    const [
      todayOrders,
      rangeSummary,
      activeCustomers,
      lowStockItems,
      inventorySummary,
      recentOrders,
      topProducts,
      expensesRes,
    ] = await Promise.all([
      pool.query(
        `SELECT COUNT(*)::int AS count, COALESCE(SUM(total_amount), 0) AS revenue
         FROM orders WHERE tenant_id = $1 AND DATE(created_at) = $2
         AND status NOT IN ('cancelled', 'failed')`,
        [tenantId, today]
      ),
      pool.query(
        `SELECT COUNT(*)::int AS order_count,
                COALESCE(SUM(total_amount), 0) AS revenue,
                COALESCE(SUM(tax_amount), 0) AS total_tax,
                COALESCE(AVG(total_amount), 0) AS avg_order_value
         FROM orders WHERE tenant_id = $1
           AND DATE(created_at) BETWEEN $2 AND $3
           AND status NOT IN ('cancelled', 'failed')`,
        [tenantId, fromDate, toDate]
      ),
      pool.query(
        `SELECT COUNT(DISTINCT customer_id)::int AS count FROM orders
         WHERE tenant_id = $1 AND status NOT IN ('cancelled', 'failed')`,
        [tenantId]
      ),
      pool.query(
        `SELECT COUNT(*)::int AS count FROM inventory
         WHERE tenant_id = $1 AND quantity_available <= low_stock_threshold`,
        [tenantId]
      ),
      pool.query(
        `SELECT COUNT(DISTINCT p.id)::int AS total_plants,
                COALESCE(SUM(i.quantity_available), 0)::int AS available_stock,
                COALESCE(SUM(i.quantity_available * p.price), 0) AS retail_valuation,
                COALESCE(SUM(i.quantity_available * p.cost_price), 0) AS cost_valuation
         FROM products p
         LEFT JOIN inventory i ON i.product_id = p.id
         WHERE p.tenant_id = $1 AND p.deleted_at IS NULL`,
        [tenantId]
      ),
      pool.query(
        `SELECT o.id, o.order_number, o.status, o.total_amount, o.payment_status, o.created_at,
                u.first_name, u.last_name
         FROM orders o
         JOIN customers c ON c.id = o.customer_id
         JOIN users u ON u.id = c.user_id
         WHERE o.tenant_id = $1
         ORDER BY o.created_at DESC LIMIT 5`,
        [tenantId]
      ),
      pool.query(
        `SELECT p.id, p.common_name, p.sku,
                COALESCE(SUM(oi.quantity), 0)::int AS units_sold,
                COALESCE(SUM(oi.total_price), 0) AS revenue
         FROM order_items oi
         JOIN orders o ON o.id = oi.order_id
         JOIN products p ON p.id = oi.product_id
         WHERE o.tenant_id = $1
           AND DATE(o.created_at) BETWEEN $2 AND $3
           AND o.status NOT IN ('cancelled', 'failed')
         GROUP BY p.id, p.common_name, p.sku
         ORDER BY units_sold DESC LIMIT 5`,
        [tenantId, fromDate, toDate]
      ),
      pool.query(
        `SELECT COALESCE(SUM(amount), 0) AS total_expenses
         FROM expenses
         WHERE tenant_id = $1 AND expense_date BETWEEN $2 AND $3`,
        [tenantId, fromDate, toDate]
      ),
    ]);

    res.json(
      successResponse({
        period: { from: fromDate, to: toDate },
        today: {
          orderCount: todayOrders.rows[0].count,
          revenue: parseFloat(todayOrders.rows[0].revenue),
        },
        thisMonth: {
          orderCount: rangeSummary.rows[0].order_count,
          revenue: parseFloat(rangeSummary.rows[0].revenue),
          totalTax: parseFloat(rangeSummary.rows[0].total_tax),
          avgOrderValue: parseFloat(rangeSummary.rows[0].avg_order_value),
        },
        inventory: {
          totalPlants: inventorySummary.rows[0].total_plants,
          availableStock: inventorySummary.rows[0].available_stock,
          retailValuation: parseFloat(inventorySummary.rows[0].retail_valuation),
          costValuation: parseFloat(inventorySummary.rows[0].cost_valuation),
        },
        expensesTotal: parseFloat(expensesRes.rows[0].total_expenses),
        activeCustomers: activeCustomers.rows[0].count,
        lowStockAlerts: lowStockItems.rows[0].count,
        recentOrders: recentOrders.rows,
        topProducts: topProducts.rows,
        totalOrders: rangeSummary.rows[0].order_count,
        totalRevenue: parseFloat(rangeSummary.rows[0].revenue),
        totalPlants: inventorySummary.rows[0].total_plants,
        totalCustomers: activeCustomers.rows[0].count,
        topSellingPlants: topProducts.rows,
      })
    );
  })
);

// ── GET /sales — daily/monthly sales breakdown ────────────────────────────────
router.get(
  '/sales',
  validate({ query: DateRangeQuery }),
  asyncHandler(async (req, res) => {
    const { fromDate, toDate } = resolveDateRange(req.query as any);

    const result = await pool.query(
      `SELECT DATE(created_at) AS date,
              COUNT(*)::int AS order_count,
              COALESCE(SUM(subtotal), 0) AS subtotal,
              COALESCE(SUM(tax_amount), 0) AS tax,
              COALESCE(SUM(discount_amount), 0) AS discount,
              COALESCE(SUM(total_amount), 0) AS total
       FROM orders
       WHERE tenant_id = $1
         AND DATE(created_at) BETWEEN $2 AND $3
         AND status NOT IN ('cancelled', 'failed')
       GROUP BY DATE(created_at)
       ORDER BY date ASC`,
      [req.tenantId, fromDate, toDate]
    );

    res.json(successResponse(result.rows));
  })
);

// ── GET /inventory-valuation — total inventory value ─────────────────────────
router.get(
  '/inventory-valuation',
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT l.name AS location_name, l.type AS location_type,
              COALESCE(SUM(i.quantity_available * p.cost_price), 0) AS cost_value,
              COALESCE(SUM(i.quantity_available * p.price), 0) AS retail_value,
              COALESCE(SUM(i.quantity_available), 0)::int AS total_units
       FROM inventory i
       JOIN products p ON p.id = i.product_id
       JOIN locations l ON l.id = i.location_id
       WHERE i.tenant_id = $1 AND p.deleted_at IS NULL
       GROUP BY l.id, l.name, l.type
       ORDER BY retail_value DESC`,
      [req.tenantId]
    );
    res.json(successResponse(result.rows));
  })
);

// ── GET /top-customers — highest spending customers ───────────────────────────
router.get(
  '/top-customers',
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT u.first_name, u.last_name, u.email, u.phone,
              COUNT(o.id)::int AS order_count,
              COALESCE(SUM(o.total_amount), 0) AS total_spent,
              c.loyalty_points
       FROM orders o
       JOIN customers c ON c.id = o.customer_id
       JOIN users u ON u.id = c.user_id
       WHERE o.tenant_id = $1 AND o.status NOT IN ('cancelled', 'failed')
       GROUP BY u.id, u.first_name, u.last_name, u.email, u.phone, c.loyalty_points
       ORDER BY total_spent DESC LIMIT 10`,
      [req.tenantId]
    );
    res.json(successResponse(result.rows));
  })
);

// ── GET /profit-expense — Revenue, COGS, Expenses & Net Profit ────────────────
router.get(
  '/profit-expense',
  validate({ query: DateRangeQuery }),
  asyncHandler(async (req, res) => {
    const { fromDate, toDate } = resolveDateRange(req.query as any);
    const [revRes, expRes] = await Promise.all([
      pool.query(
        `SELECT COALESCE(SUM(oi.total_price), 0) AS gross_revenue,
                COALESCE(SUM(oi.quantity * p.cost_price), 0) AS cogs
         FROM order_items oi
         JOIN orders o ON o.id = oi.order_id
         JOIN products p ON p.id = oi.product_id
         WHERE o.tenant_id = $1
           AND DATE(o.created_at) BETWEEN $2 AND $3
           AND o.status NOT IN ('cancelled', 'failed')`,
        [req.tenantId, fromDate, toDate]
      ),
      pool.query(
        `SELECT category, COALESCE(SUM(amount), 0) AS amount
         FROM expenses
         WHERE tenant_id = $1 AND expense_date BETWEEN $2 AND $3
         GROUP BY category
         ORDER BY amount DESC`,
        [req.tenantId, fromDate, toDate]
      ),
    ]);

    const grossRevenue = parseFloat(revRes.rows[0].gross_revenue);
    const cogs = parseFloat(revRes.rows[0].cogs);
    const operatingExpenses = expRes.rows.reduce((s, r) => s + parseFloat(r.amount), 0);
    const netProfit = parseFloat((grossRevenue - cogs - operatingExpenses).toFixed(2));

    res.json(
      successResponse({
        period: { from: fromDate, to: toDate },
        grossRevenue,
        cogs,
        operatingExpenses,
        totalExpenses: operatingExpenses,
        netProfit,
        expensesByCategory: expRes.rows,
      })
    );
  })
);

// ── Expenses CRUD ─────────────────────────────────────────────────────────────
router.get(
  '/expenses',
  asyncHandler(async (req, res) => {
    const result = await pool.query(
      `SELECT e.*, l.name AS location_name
       FROM expenses e
       LEFT JOIN locations l ON l.id = e.location_id
       WHERE e.tenant_id = $1
       ORDER BY e.expense_date DESC, e.created_at DESC
       LIMIT 100`,
      [req.tenantId]
    );
    res.json(successResponse(result.rows));
  })
);

router.post(
  '/expenses',
  requireRoles('owner', 'manager'),
  validate({ body: ExpenseDto }),
  asyncHandler(async (req, res) => {
    const b = req.body;
    const result = await pool.query(
      `INSERT INTO expenses (tenant_id, location_id, category, description, amount, expense_date, recorded_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING *`,
      [
        req.tenantId,
        b.locationId ?? null,
        b.category,
        b.description ?? b.title,
        b.amount,
        b.expenseDate ?? formatLocalDate(new Date()),
        req.user!.userId,
      ]
    );
    await auditService.log({
      tenantId: req.tenantId,
      userId: req.user!.userId,
      action: 'expense.create',
      resource: 'expenses',
      resourceId: result.rows[0].id,
      details: b,
      ipAddress: req.ip,
    });
    res.status(201).json(successResponse(result.rows[0], 'Expense recorded'));
  })
);

router.delete(
  '/expenses/:id',
  requireRoles('owner', 'manager'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const del = await pool.query(
      `DELETE FROM expenses WHERE id = $1 AND tenant_id = $2 RETURNING id`,
      [req.params.id, req.tenantId]
    );
    if (!del.rows[0]) throw new NotFoundError('Expense');
    res.json(successResponse(null, 'Expense deleted'));
  })
);

// ── GET /export — CSV export for sales, inventory, or GST ─────────────────────
router.get(
  '/export',
  validate({ query: DateRangeQuery.extend({ type: z.enum(['sales', 'inventory', 'gst', 'customers', 'expenses']).default('sales') }) }),
  asyncHandler(async (req, res) => {
    const { type } = req.query as any;
    const { fromDate, toDate } = resolveDateRange(req.query as any);
    let csv = '';

    if (type === 'customers') {
      const r = await pool.query(
        `SELECT u.first_name, u.last_name, u.phone, u.email, c.total_spent, c.loyalty_points
         FROM customers c
         JOIN users u ON u.id = c.user_id
         WHERE c.tenant_id = $1 AND u.deleted_at IS NULL
         ORDER BY c.total_spent DESC`,
        [req.tenantId]
      );
      csv = 'First Name,Last Name,Phone,Email,Total Spent,Loyalty Points\n';
      csv += r.rows
        .map((row) =>
          [
            `"${String(row.first_name ?? '').replace(/"/g, '""')}"`,
            `"${String(row.last_name ?? '').replace(/"/g, '""')}"`,
            `"${String(row.phone ?? '').replace(/"/g, '""')}"`,
            `"${String(row.email ?? '').replace(/"/g, '""')}"`,
            row.total_spent ?? 0,
            row.loyalty_points ?? 0,
          ].join(',')
        )
        .join('\n');
    } else if (type === 'expenses') {
      const r = await pool.query(
        `SELECT category, description, amount, expense_date
         FROM expenses
         WHERE tenant_id = $1 AND expense_date BETWEEN $2 AND $3
         ORDER BY expense_date DESC`,
        [req.tenantId, fromDate, toDate]
      );
      csv = 'Category,Description,Amount,Date\n';
      csv += r.rows
        .map((row) =>
          [
            row.category,
            `"${String(row.description ?? '').replace(/"/g, '""')}"`,
            row.amount,
            new Date(row.expense_date).toISOString().split('T')[0],
          ].join(',')
        )
        .join('\n');
    } else if (type === 'inventory') {
      const r = await pool.query(
        `SELECT p.sku, p.common_name, p.scientific_name, l.name AS location,
                i.quantity_available, i.quantity_reserved, i.low_stock_threshold,
                p.cost_price, p.price
         FROM inventory i
         JOIN products p ON p.id = i.product_id
         JOIN locations l ON l.id = i.location_id
         WHERE i.tenant_id = $1 AND p.deleted_at IS NULL
         ORDER BY p.common_name ASC`,
        [req.tenantId]
      );
      csv = 'SKU,Plant Name,Scientific Name,Location,Available,Reserved,Threshold,Cost Price,Selling Price\n';
      csv += r.rows
        .map((row) =>
          [
            row.sku,
            `"${String(row.common_name).replace(/"/g, '""')}"`,
            `"${String(row.scientific_name ?? '').replace(/"/g, '""')}"`,
            `"${String(row.location).replace(/"/g, '""')}"`,
            row.quantity_available,
            row.quantity_reserved,
            row.low_stock_threshold,
            row.cost_price,
            row.price,
          ].join(',')
        )
        .join('\n');
    } else {
      const r = await pool.query(
        `SELECT o.order_number, DATE(o.created_at) AS order_date, o.status,
                o.subtotal, o.discount_amount, o.tax_amount, o.total_amount,
                o.payment_method, o.payment_status
         FROM orders o
         WHERE o.tenant_id = $1 AND DATE(o.created_at) BETWEEN $2 AND $3
         ORDER BY o.created_at DESC`,
        [req.tenantId, fromDate, toDate]
      );
      csv = 'Order Number,Date,Status,Subtotal,Discount,GST Tax,Total Amount,Payment Method,Payment Status\n';
      csv += r.rows
        .map((row) =>
          [
            row.order_number,
            new Date(row.order_date).toISOString().split('T')[0],
            row.status,
            row.subtotal,
            row.discount_amount,
            row.tax_amount,
            row.total_amount,
            row.payment_method,
            row.payment_status,
          ].join(',')
        )
        .join('\n');
    }

    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="avrgreen-${type}-${fromDate}-to-${toDate}.csv"`);
    res.send(csv);
  })
);

export default router;
