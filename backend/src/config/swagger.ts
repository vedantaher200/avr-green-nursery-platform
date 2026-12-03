import swaggerUi from 'swagger-ui-express';
import { Application } from 'express';

const openApiSpec = {
  openapi: '3.0.3',
  info: {
    title: 'AVR GREEN Enterprise Nursery Management API',
    version: '1.0.0',
    description: 'Production REST API for Multi-Tenant Nursery Operations, Inventory, Orders, Billing, Delivery & Reporting.',
  },
  servers: [
    { url: '/api/v1', description: 'API v1' },
  ],
  components: {
    securitySchemes: {
      bearerAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
      },
    },
  },
  security: [{ bearerAuth: [] }],
  paths: {
    '/auth/register': { post: { tags: ['Auth'], summary: 'Register customer or nursery owner' } },
    '/auth/login': { post: { tags: ['Auth'], summary: 'Authenticate with email/password or phone/PIN' } },
    '/auth/refresh': { post: { tags: ['Auth'], summary: 'Rotate refresh token pair' } },
    '/auth/forgot-password': { post: { tags: ['Auth'], summary: 'Request password reset token' } },
    '/auth/reset-password': { post: { tags: ['Auth'], summary: 'Reset password using token' } },
    '/auth/change-password': { post: { tags: ['Auth'], summary: 'Change authenticated user password' } },
    '/auth/me': { get: { tags: ['Auth'], summary: 'Get authenticated user profile' } },
    '/auth/profile': { patch: { tags: ['Auth'], summary: 'Update authenticated user profile' } },
    '/products': {
      get: { tags: ['Catalog'], summary: 'List active plants and products' },
      post: { tags: ['Catalog'], summary: 'Create a plant/product' },
    },
    '/products/{id}': {
      get: { tags: ['Catalog'], summary: 'Get plant details' },
      patch: { tags: ['Catalog'], summary: 'Update plant details' },
      delete: { tags: ['Catalog'], summary: 'Soft-delete plant' },
    },
    '/products/categories/all': { get: { tags: ['Catalog'], summary: 'List categories' } },
    '/products/categories': { post: { tags: ['Catalog'], summary: 'Create category' } },
    '/inventory': { get: { tags: ['Inventory'], summary: 'List stock levels' } },
    '/inventory/low-stock': { get: { tags: ['Inventory'], summary: 'List low-stock items' } },
    '/inventory/adjust': { post: { tags: ['Inventory'], summary: 'Stock in, adjustment, or damage write-off' } },
    '/inventory/transfer': { post: { tags: ['Inventory'], summary: 'Request inter-location stock transfer' } },
    '/inventory/transfers': { get: { tags: ['Inventory'], summary: 'List stock transfers' } },
    '/inventory/transfers/{id}/status': { patch: { tags: ['Inventory'], summary: 'Approve, dispatch, or receive transfer' } },
    '/orders': {
      get: { tags: ['Orders'], summary: 'List orders' },
      post: { tags: ['Orders'], summary: 'Create order with atomic stock reservation' },
    },
    '/orders/{id}': { get: { tags: ['Orders'], summary: 'Get order details' } },
    '/orders/{id}/status': { patch: { tags: ['Orders'], summary: 'Update order status or cancel' } },
    '/invoices': { get: { tags: ['Billing'], summary: 'List GST tax invoices' } },
    '/invoices/{orderId}/pdf': { get: { tags: ['Billing'], summary: 'Download GST PDF invoice' } },
    '/management/payments/initiate': { post: { tags: ['Billing'], summary: 'Initiate payment via configured provider' } },
    '/management/payments/verify': { post: { tags: ['Billing'], summary: 'Verify payment and confirm order' } },
    '/management/customers': {
      get: { tags: ['Customers'], summary: 'List customers' },
      post: { tags: ['Customers'], summary: 'Create customer' },
    },
    '/management/staff': {
      get: { tags: ['Employees'], summary: 'List employees' },
      post: { tags: ['Employees'], summary: 'Create employee' },
    },
    '/management/attendance': {
      get: { tags: ['Employees'], summary: 'Get attendance records by date' },
      post: { tags: ['Employees'], summary: 'Check-in, check-out, or mark attendance' },
    },
    '/management/settings': {
      get: { tags: ['Settings'], summary: 'Get nursery, company, tax & invoice settings' },
      put: { tags: ['Settings'], summary: 'Update nursery, company, tax & invoice settings' },
    },
    '/management/notifications': { get: { tags: ['Notifications'], summary: 'List user notifications' } },
    '/management/audit-logs': { get: { tags: ['Audit'], summary: 'List tenant activity audit logs' } },
    '/reports/dashboard': { get: { tags: ['Reports'], summary: 'KPI summary with date filters' } },
    '/reports/sales': { get: { tags: ['Reports'], summary: 'Daily sales breakdown' } },
    '/reports/inventory-valuation': { get: { tags: ['Reports'], summary: 'Inventory valuation by location' } },
    '/reports/profit-expense': { get: { tags: ['Reports'], summary: 'Gross revenue, COGS, expenses & net profit' } },
    '/reports/export': { get: { tags: ['Reports'], summary: 'Export CSV report' } },
    '/deliveries/agent/me': { get: { tags: ['Delivery'], summary: 'Delivery agent assigned route' } },
    '/deliveries/track/{orderId}': { get: { tags: ['Delivery'], summary: 'Live tracking status' } },
  },
};

export function mountSwagger(app: Application): void {
  app.use('/api-docs', swaggerUi.serve, swaggerUi.setup(openApiSpec));
  app.get('/api-docs.json', (_req, res) => res.json(openApiSpec));
}
