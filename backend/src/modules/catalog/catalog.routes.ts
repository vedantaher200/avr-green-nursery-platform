import { Router } from 'express';
import { authenticate } from '../../middlewares/auth.middleware';
import { requirePermission } from '../../middlewares/rbac.middleware';
import { validate, uuidParam, paginationQuery } from '../../middlewares/validate.middleware';
import { asyncHandler, NotFoundError, ValidationError } from '../../middlewares/error.middleware';
import { successResponse, paginationMeta } from '../../shared/response';
import { pool } from '../../config/database';
import { auditService } from '../../shared/audit.service';
import { z } from 'zod';

// ─────────────────────────────────────────────────────────────────────────────
// Catalog Module — Products & Categories
// ─────────────────────────────────────────────────────────────────────────────

const CreateProductDto = z.object({
  sku: z.string().min(2).max(50),
  categoryId: z.string().uuid().optional().nullable(),
  supplierId: z.string().uuid().optional().nullable(),
  commonName: z.string().min(2).max(255),
  scientificName: z.string().optional().nullable(),
  crop: z.string().optional().nullable(),
  variety: z.string().optional().nullable(),
  sellingUnit: z.string().optional(),
  traySize: z.number().int().positive().optional(),
  minOrderQty: z.number().int().positive().optional(),
  description: z.string().optional().nullable(),
  careInstructions: z.record(z.string()).optional(),
  price: z.number().positive(),
  costPrice: z.number().nonnegative(),
  plantPrice: z.number().nonnegative().optional(),
  trayPrice: z.number().nonnegative().optional(),
  bulkPrice: z.number().nonnegative().optional(),
  initialStock: z.number().int().min(0).optional(),
  futureStock: z.number().int().min(0).optional(),
  expectedReadyDate: z.string().optional().nullable(),
  locationId: z.string().uuid().optional().nullable(),
  images: z.array(z.string()).optional(),
  barcode: z.string().optional().nullable(),
  status: z.enum(['active', 'discontinued', 'out_of_stock']).optional(),
});

const UpdateProductDto = CreateProductDto.partial();

const CategoryDto = z.object({
  name: z.string().min(2).max(100),
  slug: z.string().min(2).max(100).optional(),
  parentId: z.string().uuid().optional().nullable(),
  iconUrl: z.string().optional().nullable(),
});

const router = Router();

// ── GET /products — paginated product list ────────────────────────────────────
router.get(
  '/',
  validate({ query: paginationQuery }),
  asyncHandler(async (req, res) => {
    const {
      page,
      limit,
      search,
      sortBy,
      sortOrder,
      crop,
      variety,
      category,
      categoryId,
      tenantId: queryTenantId,
      includeInactive,
    } = req.query as any;

    const isOwnerOrStaff = Boolean(req.user && req.user.roleName !== 'customer' && req.user.tenantId);
    const offset = (page - 1) * limit;

    let extraFilters = '';
    const params: unknown[] = [];

    // Owner/Manager/Staff always scoped strictly to their own tenant
    const targetTenantId = isOwnerOrStaff ? req.user!.tenantId : (queryTenantId as string | undefined);

    if (targetTenantId) {
      params.push(targetTenantId);
      extraFilters += ` AND p.tenant_id = $${params.length}`;
    }

    if (!(isOwnerOrStaff && includeInactive === 'true')) {
      extraFilters += ` AND p.status = 'active'`;
    }

    if (search) {
      params.push(`%${search}%`);
      extraFilters += ` AND (p.common_name ILIKE $${params.length} OR p.scientific_name ILIKE $${params.length} OR p.sku ILIKE $${params.length} OR p.crop ILIKE $${params.length} OR p.variety ILIKE $${params.length})`;
    }

    if (crop && crop !== 'all') {
      params.push(crop);
      extraFilters += ` AND p.crop = $${params.length}`;
    }

    if (variety && variety !== 'all') {
      params.push(variety);
      extraFilters += ` AND p.variety = $${params.length}`;
    }

    if (categoryId) {
      params.push(categoryId);
      extraFilters += ` AND p.category_id = $${params.length}`;
    } else if (category && category !== 'all') {
      params.push(category);
      extraFilters += ` AND (c.slug = $${params.length} OR c.name ILIKE $${params.length})`;
    }

    const validSortCols: Record<string, string> = {
      name: 'p.common_name',
      price: 'p.price',
      created_at: 'p.created_at',
      sku: 'p.sku',
    };
    const orderCol = validSortCols[sortBy] ?? 'p.created_at';
    const orderDir = sortOrder === 'asc' ? 'ASC' : 'DESC';

    const countParams = [...params];
    const countQuery = `
      SELECT COUNT(DISTINCT p.id) FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.deleted_at IS NULL
      ${extraFilters}
    `;

    params.push(limit);
    const limitIdx = params.length;
    params.push(offset);
    const offsetIdx = params.length;

    const query = `
      SELECT p.*, c.name AS category_name, s.name AS supplier_name,
             n.name AS nursery_name,
             COALESCE(n.rating, 4.8) AS nursery_rating,
             COALESCE(n.review_count, 0) AS review_count,
             COALESCE(SUM(i.quantity_available), 0)::INT AS total_stock
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      LEFT JOIN suppliers s ON s.id = p.supplier_id
      LEFT JOIN nurseries n ON n.tenant_id = p.tenant_id
      LEFT JOIN inventory i ON i.product_id = p.id
      WHERE p.deleted_at IS NULL
      ${extraFilters}
      GROUP BY p.id, c.name, s.name, n.name, n.rating, n.review_count
      ORDER BY ${orderCol} ${orderDir}
      LIMIT $${limitIdx} OFFSET $${offsetIdx}
    `;

    const [rows, countResult] = await Promise.all([
      pool.query(query, params),
      pool.query(countQuery, countParams),
    ]);

    const total = parseInt(countResult.rows[0].count, 10);
    res.json(successResponse(rows.rows, undefined, paginationMeta(total, page, limit)));
  })
);

// ── Categories endpoints (must precede /:id) ──────────────────────────────────
router.get(
  '/categories/all',
  asyncHandler(async (req, res) => {
    const queryTenantId = req.query.tenantId as string | undefined;
    const isOwnerOrStaff = Boolean(req.user && req.user.roleName !== 'customer' && req.user.tenantId);
    const tenantId = isOwnerOrStaff ? req.user!.tenantId : queryTenantId ?? req.tenantId;

    const result = tenantId
      ? await pool.query(
          `SELECT id, tenant_id, name, slug, parent_id, icon_url
           FROM categories WHERE tenant_id = $1
           ORDER BY name ASC`,
          [tenantId]
        )
      : await pool.query(
          `SELECT DISTINCT ON (slug) id, tenant_id, name, slug, parent_id, icon_url
           FROM categories
           ORDER BY slug, name ASC`
        );

    res.json(successResponse(result.rows));
  })
);

router.post(
  '/categories',
  authenticate,
  requirePermission('catalog.write'),
  validate({ body: CategoryDto }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const { name, slug, parentId, iconUrl } = req.body;
    const resolvedSlug =
      slug ??
      name
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '-')
        .replace(/(^-|-$)/g, '');

    const result = await pool.query(
      `INSERT INTO categories (tenant_id, name, slug, parent_id, icon_url)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [req.tenantId, name, resolvedSlug, parentId ?? null, iconUrl ?? null]
    );

    await auditService.log({
      tenantId: req.tenantId,
      userId: req.user!.userId,
      action: 'category.create',
      resource: 'categories',
      resourceId: result.rows[0].id,
      details: { name, slug: resolvedSlug },
      ipAddress: req.ip,
    });

    res.status(201).json(successResponse(result.rows[0], 'Category created'));
  })
);

router.patch(
  '/categories/:id',
  authenticate,
  requirePermission('catalog.write'),
  validate({ params: uuidParam, body: CategoryDto.partial() }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const { name, slug, parentId, iconUrl } = req.body;
    const result = await pool.query(
      `UPDATE categories SET
         name = COALESCE($1, name),
         slug = COALESCE($2, slug),
         parent_id = COALESCE($3, parent_id),
         icon_url = COALESCE($4, icon_url),
         updated_at = NOW()
       WHERE id = $5 AND tenant_id = $6
       RETURNING *`,
      [name ?? null, slug ?? null, parentId ?? null, iconUrl ?? null, req.params.id, req.tenantId]
    );
    if (!result.rows[0]) throw new NotFoundError('Category');
    res.json(successResponse(result.rows[0], 'Category updated'));
  })
);

router.delete(
  '/categories/:id',
  authenticate,
  requirePermission('catalog.write'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const result = await pool.query(
      `DELETE FROM categories WHERE id = $1 AND tenant_id = $2 RETURNING id`,
      [req.params.id, req.tenantId]
    );
    if (!result.rows[0]) throw new NotFoundError('Category');
    res.json(successResponse(null, 'Category deleted'));
  })
);

// ── GET /products/:id — single product ───────────────────────────────────────
router.get(
  '/:id',
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    const isOwnerOrStaff = Boolean(req.user && req.user.roleName !== 'customer' && req.user.tenantId);

    const params: unknown[] = [req.params.id];
    let tenantFilter = '';
    if (isOwnerOrStaff) {
      params.push(req.user!.tenantId);
      tenantFilter = `AND p.tenant_id = $2`;
    }

    const result = await pool.query(
      `SELECT p.*, c.name AS category_name, s.name AS supplier_name,
              n.name AS nursery_name, COALESCE(SUM(i.quantity_available), 0)::INT AS total_stock
       FROM products p
       LEFT JOIN categories c ON c.id = p.category_id
       LEFT JOIN suppliers s ON s.id = p.supplier_id
       LEFT JOIN nurseries n ON n.tenant_id = p.tenant_id
       LEFT JOIN inventory i ON i.product_id = p.id
       WHERE p.id = $1 ${tenantFilter} AND p.deleted_at IS NULL
       GROUP BY p.id, c.name, s.name, n.name`,
      params
    );
    if (!result.rows[0]) throw new NotFoundError('Product');
    res.json(successResponse(result.rows[0]));
  })
);

// ── POST /products — create product (optionally with initial stock) ───────────
router.post(
  '/',
  authenticate,
  requirePermission('catalog.write'),
  validate({ body: CreateProductDto }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const d = req.body;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const traySize = d.traySize ?? 104;
      const plantPrice = d.plantPrice ?? Number((d.price / traySize).toFixed(2));
      const trayPrice = d.trayPrice ?? d.price;
      const bulkPrice = d.bulkPrice ?? Number((plantPrice * 0.85).toFixed(2));

      const result = await client.query(
        `INSERT INTO products
           (tenant_id, sku, category_id, supplier_id, common_name, scientific_name,
            crop, variety, selling_unit, tray_size, tray_capacity, min_order_qty,
            description, care_instructions, price, cost_price,
            plant_price, tray_price, bulk_price, future_stock, expected_ready_date,
            images, barcode, status)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23)
         RETURNING *`,
        [
          req.tenantId,
          d.sku,
          d.categoryId ?? null,
          d.supplierId ?? null,
          d.commonName,
          d.scientificName ?? null,
          d.crop ?? null,
          d.variety ?? null,
          d.sellingUnit ?? 'seedling',
          traySize,
          d.minOrderQty ?? 1,
          d.description ?? null,
          JSON.stringify(d.careInstructions ?? {}),
          d.price,
          d.costPrice,
          plantPrice,
          trayPrice,
          bulkPrice,
          d.futureStock ?? 0,
          d.expectedReadyDate ? new Date(d.expectedReadyDate) : null,
          JSON.stringify(d.images ?? []),
          d.barcode ?? null,
          d.status ?? 'active',
        ]
      );
      const product = result.rows[0];

      // Create initial inventory record if initialStock is provided or default to 0 at primary location
      let locId = d.locationId as string | undefined;
      if (!locId) {
        const locRes = await client.query(
          `SELECT id FROM locations WHERE tenant_id = $1 ORDER BY created_at ASC LIMIT 1`,
          [req.tenantId]
        );
        locId = locRes.rows[0]?.id;
      }
      if (locId && d.initialStock !== undefined) {
        const invRes = await client.query(
          `INSERT INTO inventory (tenant_id, product_id, location_id, quantity_available, batch_number)
           VALUES ($1, $2, $3, $4, 'DEFAULT_BATCH')
           RETURNING id`,
          [req.tenantId, product.id, locId, d.initialStock]
        );
        if (d.initialStock > 0) {
          await client.query(
            `INSERT INTO inventory_movements (tenant_id, inventory_id, type, quantity, notes, performed_by)
             VALUES ($1, $2, 'purchase_in', $3, 'Initial product stock', $4)`,
            [req.tenantId, invRes.rows[0].id, d.initialStock, req.user!.userId]
          );
        }
      }

      await auditService.log(
        {
          tenantId: req.tenantId,
          userId: req.user!.userId,
          action: 'product.create',
          resource: 'products',
          resourceId: product.id,
          details: { sku: d.sku, commonName: d.commonName, price: d.price },
          ipAddress: req.ip,
        },
        client
      );

      await client.query('COMMIT');
      res.status(201).json(successResponse({ ...product, total_stock: d.initialStock ?? 0 }, 'Product created'));
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  })
);

// ── PATCH /products/:id — update product ─────────────────────────────────────
router.patch(
  '/:id',
  authenticate,
  requirePermission('catalog.write'),
  validate({ params: uuidParam, body: UpdateProductDto }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const { id } = req.params;
    const d = req.body;
    const result = await pool.query(
      `UPDATE products SET
         sku = COALESCE($1, sku),
         category_id = COALESCE($2, category_id),
         supplier_id = COALESCE($3, supplier_id),
         common_name = COALESCE($4, common_name),
         scientific_name = COALESCE($5, scientific_name),
         crop = COALESCE($6, crop),
         variety = COALESCE($7, variety),
         selling_unit = COALESCE($8, selling_unit),
         tray_size = COALESCE($9, tray_size),
         tray_capacity = COALESCE($9, tray_capacity),
         min_order_qty = COALESCE($10, min_order_qty),
         description = COALESCE($11, description),
         care_instructions = COALESCE($12, care_instructions),
         price = COALESCE($13, price),
         cost_price = COALESCE($14, cost_price),
         plant_price = COALESCE($15, plant_price),
         tray_price = COALESCE($16, tray_price),
         bulk_price = COALESCE($17, bulk_price),
         images = COALESCE($18, images),
         barcode = COALESCE($19, barcode),
         status = COALESCE($20, status),
         price_updated_at = CASE WHEN $13 IS NOT NULL THEN NOW() ELSE price_updated_at END,
         updated_at = NOW()
       WHERE id = $21 AND tenant_id = $22 AND deleted_at IS NULL
       RETURNING *`,
      [
        d.sku ?? null,
        d.categoryId ?? null,
        d.supplierId ?? null,
        d.commonName ?? null,
        d.scientificName ?? null,
        d.crop ?? null,
        d.variety ?? null,
        d.sellingUnit ?? null,
        d.traySize ?? null,
        d.minOrderQty ?? null,
        d.description ?? null,
        d.careInstructions ? JSON.stringify(d.careInstructions) : null,
        d.price ?? null,
        d.costPrice ?? null,
        d.plantPrice ?? null,
        d.trayPrice ?? null,
        d.bulkPrice ?? null,
        d.images ? JSON.stringify(d.images) : null,
        d.barcode ?? null,
        d.status ?? null,
        id,
        req.tenantId,
      ]
    );
    if (!result.rows[0]) throw new NotFoundError('Product');

    await auditService.log({
      tenantId: req.tenantId,
      userId: req.user!.userId,
      action: 'product.update',
      resource: 'products',
      resourceId: id,
      details: d,
      ipAddress: req.ip,
    });

    res.json(successResponse(result.rows[0], 'Product updated'));
  })
);

// ── DELETE /products/:id — soft delete ───────────────────────────────────────
router.delete(
  '/:id',
  authenticate,
  requirePermission('catalog.write'),
  validate({ params: uuidParam }),
  asyncHandler(async (req, res) => {
    if (!req.tenantId) throw new ValidationError('Tenant context is required');
    const result = await pool.query(
      `UPDATE products SET deleted_at = NOW(), updated_at = NOW()
       WHERE id = $1 AND tenant_id = $2 AND deleted_at IS NULL
       RETURNING id, common_name`,
      [req.params.id, req.tenantId]
    );
    if (!result.rows[0]) throw new NotFoundError('Product');

    await auditService.log({
      tenantId: req.tenantId,
      userId: req.user!.userId,
      action: 'product.delete',
      resource: 'products',
      resourceId: req.params.id,
      details: { commonName: result.rows[0].common_name },
      ipAddress: req.ip,
    });

    res.json(successResponse(null, 'Product deleted'));
  })
);

export default router;
