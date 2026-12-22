const AppError = require('../../exceptions/AppError');

const ORDER_SELECT = '*,order_items(*)';
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function configuration() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new AppError(
      'Order storage is not configured. Set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.',
      503
    );
  }
  return { url: url.replace(/\/$/, ''), key };
}

async function request(resource, { method = 'GET', query, body, prefer } = {}) {
  const { url, key } = configuration();
  const endpoint = new URL(`${url}/rest/v1/${resource}`);
  for (const [name, value] of Object.entries(query || {})) {
    endpoint.searchParams.set(name, String(value));
  }

  let response;
  try {
    response = await fetch(endpoint, {
      method,
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`,
        'Content-Type': 'application/json',
        ...(prefer ? { Prefer: prefer } : {}),
      },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(10000),
    });
  } catch (error) {
    console.error('Supabase order storage request failed:', error.message);
    throw new AppError('Order storage service could not be reached.', 502);
  }

  if (!response.ok) {
    let errorCode;
    try {
      const error = await response.json();
      errorCode = typeof error.code === 'string' ? error.code : undefined;
    } catch (error) {
      console.error('Could not parse Supabase order storage error response:', error.message);
    }
    console.error(
      `Supabase order storage returned HTTP ${response.status}` +
        `${errorCode ? ` (${errorCode})` : ''}.`
    );
    if (errorCode === 'PGRST202') {
      throw new AppError(
        'Supabase order creation is not installed. Run the orders migration in the Supabase SQL Editor.',
        503
      );
    }
    if (['PGRST205', '42P01', '42703'].includes(errorCode)) {
      throw new AppError(
        'Supabase order tables do not match the app schema. Rerun the orders migration.',
        503
      );
    }
    if ([401, 403].includes(response.status) || errorCode === '42501') {
      throw new AppError(
        'Supabase rejected the backend service key or its order permissions.',
        503
      );
    }
    throw new AppError('Order storage service rejected the request.', 502);
  }

  if (response.status === 204) return null;
  const text = await response.text();
  return text ? JSON.parse(text) : null;
}

async function createOrderWithItems(order, items) {
  return request('rpc/create_order_with_items', {
    method: 'POST',
    body: { order_data: order, item_data: items },
  });
}

function getOrders({ userId, status, admin = false } = {}) {
  const query = {
    select: ORDER_SELECT,
    order: 'created_at.desc',
    limit: 100,
  };
  if (!admin) query.user_id = `eq.${userId}`;
  if (status) query.status = `eq.${status}`;
  return request('orders', { query });
}

async function getOrderById(id, { userId, admin = false } = {}) {
  if (!UUID_PATTERN.test(id)) return null;
  const query = { select: ORDER_SELECT, id: `eq.${id}`, limit: 1 };
  if (!admin) query.user_id = `eq.${userId}`;
  const rows = await request('orders', { query });
  return rows[0] || null;
}

async function findOrderByNumber(orderNumber) {
  const rows = await request('orders', {
    query: {
      select: 'id',
      order_number: `eq.${orderNumber}`,
      limit: 1,
    },
  });
  return rows[0] || null;
}

async function updateOrder(
  id,
  values,
  { expectedStatus, expectedPaymentStatus } = {},
) {
  const query = { id: `eq.${id}`, select: ORDER_SELECT };
  if (expectedStatus) query.status = `eq.${expectedStatus}`;
  if (expectedPaymentStatus) {
    query.payment_status = `eq.${expectedPaymentStatus}`;
  }
  const rows = await request('orders', {
    method: 'PATCH',
    query,
    body: { ...values, updated_at: new Date().toISOString() },
    prefer: 'return=representation',
  });
  return rows[0] || null;
}

function getSellerOrders(sellerId, limit = 100) {
  return request('orders', {
    query: {
      select: '*,order_items!inner(*)',
      'order_items.seller_id': `eq.${sellerId}`,
      order: 'created_at.desc',
      limit: Math.min(Math.max(Number(limit) || 100, 1), 1000),
    },
  });
}

module.exports = {
  createOrderWithItems,
  getOrders,
  getOrderById,
  findOrderByNumber,
  updateOrder,
  getSellerOrders,
  UUID_PATTERN,
};
