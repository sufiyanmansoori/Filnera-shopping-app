const AppError = require('../../exceptions/AppError');

function configuration() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new AppError(
      'Seller wallet storage is not configured. Set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.',
      503
    );
  }
  return { url: url.replace(/\/$/, ''), key };
}

async function request(resource, { method = 'GET', query, body } = {}) {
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
      },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(10000),
    });
  } catch (error) {
    console.error('Supabase seller wallet request failed:', error.message);
    throw new AppError('Seller wallet storage could not be reached.', 502);
  }

  if (!response.ok) {
    let errorCode;
    try {
      const error = await response.json();
      errorCode = typeof error.code === 'string' ? error.code : undefined;
    } catch (error) {
      console.error('Could not parse seller wallet storage error:', error.message);
    }
    console.error(
      `Supabase seller wallet storage returned HTTP ${response.status}` +
        `${errorCode ? ` (${errorCode})` : ''}.`
    );
    if (['PGRST202', 'PGRST205', '42P01', '42703'].includes(errorCode)) {
      throw new AppError(
        'Seller wallet storage is not installed or does not match the app schema. Run the seller wallet migration.',
        503
      );
    }
    if ([401, 403].includes(response.status) || errorCode === '42501') {
      throw new AppError('Supabase rejected the backend seller wallet permissions.', 503);
    }
    throw new AppError('Seller wallet storage rejected the request.', 502);
  }

  if (response.status === 204) return null;
  const text = await response.text();
  return text ? JSON.parse(text) : null;
}

function getTransactions(sellerId) {
  return request('seller_transactions', {
    query: {
      select: 'id,amount,type,status,description,created_at',
      seller_id: `eq.${sellerId}`,
      order: 'created_at.desc',
      limit: 100,
    },
  });
}

function getBalanceSummary(sellerId) {
  return request('rpc/get_seller_wallet_summary', {
    method: 'POST',
    body: { p_seller_id: sellerId },
  });
}

module.exports = { getTransactions, getBalanceSummary };
