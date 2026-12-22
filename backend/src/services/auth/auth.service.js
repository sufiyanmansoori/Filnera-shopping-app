const bcrypt = require('bcryptjs');
const User = require('../../models/User.model');
const { signToken } = require('../../utils/jwt');
const { registerSchema, loginSchema } = require('../../validators/auth.validator');
const AppError = require('../../exceptions/AppError');
const ConflictError = require('../../exceptions/ConflictError');
const AuthenticationError = require('../../exceptions/AuthenticationError');

function validate(schema, value) {
  const { error, value: validated } = schema.validate(value, {
    abortEarly: false,
    stripUnknown: true,
  });
  if (error) throw new AppError(error.details[0].message, 400);
  return validated;
}

function publicUser(user) {
  return {
    id: user._id.toString(),
    email: user.email || '',
    phone: user.phone || '',
    fullName: user.name,
    roles: user.roles,
  };
}

function issueSession(user) {
  const token = signToken({ sub: user._id.toString(), roles: user.roles });
  return { token, user: publicUser(user) };
}

async function register(input) {
  const data = validate(registerSchema, {
    ...input,
    name: input.name || input.fullName,
    email: typeof input.email === 'string' ? input.email.trim().toLowerCase() : input.email,
  });

  if (await User.exists({ email: data.email })) {
    throw new ConflictError('An account with this email already exists');
  }

  let user;
  try {
    user = await User.create({
      name: data.name.trim(),
      email: data.email,
      phone: data.phone || '',
      password: await bcrypt.hash(data.password, 12),
      roles: ['customer'],
    });
  } catch (error) {
    if (error.code === 11000) {
      throw new ConflictError('An account with this email already exists');
    }
    throw error;
  }
  return issueSession(user);
}

async function login(input) {
  const data = validate(loginSchema, {
    ...input,
    email: typeof input.email === 'string' ? input.email.trim().toLowerCase() : input.email,
  });
  const user = await User.findOne({ email: data.email }).select('+password');
  if (!user || !user.password || !(await bcrypt.compare(data.password, user.password))) {
    throw new AuthenticationError('Invalid email or password');
  }
  return issueSession(user);
}

async function exchangeSupabaseSession(accessToken) {
  const supabaseUrl = process.env.SUPABASE_URL;
  const supabaseApiKey = process.env.SUPABASE_ANON_KEY || process.env.SUPABASE_PUBLISHABLE_KEY;
  if (!supabaseUrl || !supabaseApiKey) {
    throw new AppError('Supabase authentication is not configured.', 503);
  }
  if (typeof accessToken !== 'string' || accessToken.trim().length === 0) {
    throw new AuthenticationError('A Supabase access token is required');
  }

  let response;
  try {
    response = await fetch(`${supabaseUrl.replace(/\/$/, '')}/auth/v1/user`, {
      headers: {
        apikey: supabaseApiKey,
        Authorization: `Bearer ${accessToken}`,
      },
      signal: AbortSignal.timeout(10000),
    });
  } catch (error) {
    throw new AppError('Could not verify the Supabase session.', 502);
  }
  if (!response.ok) {
    if (response.status === 401 || response.status === 403) {
      throw new AuthenticationError('Invalid or expired Supabase session');
    }
    throw new AppError('Supabase could not verify the session.', 502);
  }

  const supabaseUser = await response.json();
  const rawEmail =
    typeof supabaseUser.email === 'string' ? supabaseUser.email.trim().toLowerCase() : '';
  const email = supabaseUser.email_confirmed_at ? rawEmail : '';
  const phone = String(supabaseUser.phone || supabaseUser.user_metadata?.phone || '').trim();
  const phoneIsVerified = Boolean(phone && supabaseUser.phone_confirmed_at);
  if (!supabaseUser.id || (!email && !phoneIsVerified)) {
    throw new AuthenticationError('Verify your phone number or email before signing in');
  }

  let user = await User.findOne({ supabaseId: supabaseUser.id });
  if (!user) {
    if (email) user = await User.findOne({ email });
    if (user) {
      user.supabaseId = supabaseUser.id;
      user.name =
        user.name ||
        supabaseUser.user_metadata?.full_name ||
        supabaseUser.user_metadata?.name ||
        phone ||
        email.split('@')[0];
      if (!user.phone && phone) {
        user.phone = phone;
      }
      await user.save();
    } else {
      user = await User.create({
        supabaseId: supabaseUser.id,
        ...(email ? { email } : {}),
        name:
          supabaseUser.user_metadata?.full_name ||
          supabaseUser.user_metadata?.name ||
          phone ||
          email.split('@')[0],
        phone,
        roles: ['customer'],
      });
    }
  } else {
    let changed = false;
    if (email && user.email !== email) {
      const emailOwner = await User.findOne({ email });
      if (emailOwner && String(emailOwner._id) !== String(user._id)) {
        throw new ConflictError('This email is already linked to another account.');
      }
      user.email = email;
      changed = true;
    }
    if (phone && user.phone !== phone) {
      user.phone = phone;
      changed = true;
    }
    if (changed) await user.save();
  }

  return issueSession(user);
}

module.exports = { register, login, exchangeSupabaseSession };
