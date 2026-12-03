import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import crypto from 'crypto';
import { v4 as uuidv4 } from 'uuid';
import { config } from '../../config';
import { redis, REDIS_KEYS } from '../../config/redis';
import { authRepository } from './auth.repository';
import {
  ConflictError,
  NotFoundError,
  UnauthorizedError,
  ValidationError,
} from '../../middlewares/error.middleware';
import type {
  RegisterDtoType,
  LoginDtoType,
  RefreshTokenDtoType,
  ForgotPasswordDtoType,
  ResetPasswordDtoType,
  ChangePasswordDtoType,
  UpdateProfileDtoType,
} from './auth.dto';
import type { JwtPayload } from '../../middlewares/auth.middleware';
import { logger } from '../../shared/logger';
import { auditService } from '../../shared/audit.service';

// ─────────────────────────────────────────────────────────────────────────────
// Auth Service — all business logic for authentication
// ─────────────────────────────────────────────────────────────────────────────

const BCRYPT_ROUNDS = 12;
const STARTER_PLAN_ID = '00000000-0000-0000-0000-000000000001';

/** Validates an RFC 6238 SHA-1 TOTP code for a Base32 user secret. */
function verifyTotp(secret: string, code: string, now = Date.now()): boolean {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const normalized = secret.replace(/[\s=-]/g, '').toUpperCase();
  if (!/^[A-Z2-7]+$/.test(normalized)) return false;

  let bits = 0;
  let value = 0;
  const bytes: number[] = [];
  for (const char of normalized) {
    value = (value << 5) | alphabet.indexOf(char);
    bits += 5;
    if (bits >= 8) {
      bytes.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }

  // Allow one 30-second interval either side to tolerate clock skew.
  for (const offset of [-1, 0, 1]) {
    const counter = Math.floor(now / 30_000) + offset;
    const buffer = Buffer.alloc(8);
    buffer.writeBigUInt64BE(BigInt(counter));
    const digest = crypto.createHmac('sha1', Buffer.from(bytes)).update(buffer).digest();
    const index = digest[digest.length - 1] & 0x0f;
    const token = (((digest[index] & 0x7f) * 0x1000000) + (digest[index + 1] * 0x10000) + (digest[index + 2] * 0x100) + digest[index + 3]) % 1000000;
    const expected = token.toString().padStart(6, '0');
    if (crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(code))) return true;
  }
  return false;
}

export const authService = {
  // ──────────────────────────────────────────────────────────────────────────
  // REGISTER
  // ──────────────────────────────────────────────────────────────────────────
  async register(dto: RegisterDtoType) {
    const cleanPhone = dto.phone.replace(/[^0-9]/g, '');
    const userEmail = dto.email || `${cleanPhone}@farmer.avrgreen.in`;

    // 1. Check for duplicate phone or email
    if (await authRepository.phoneExists(dto.phone)) {
      throw new ConflictError('Mobile number is already registered');
    }
    if (await authRepository.emailExists(userEmail)) {
      throw new ConflictError('Email or mobile identity is already registered');
    }

    // 2. Find role
    const role = await authRepository.findRoleByName(dto.role);
    if (!role) throw new ValidationError(`Role '${dto.role}' not found`);

    // 3. Hash password or 6-digit PIN
    const secret = dto.password || dto.pin;
    if (!secret) throw new ValidationError('Password or 6-digit PIN is required');
    const passwordHash = await bcrypt.hash(secret, BCRYPT_ROUNDS);

    // 4. Create tenant if owner is registering a new nursery
    let tenantId: string | null = null;
    if (dto.role === 'owner' && dto.nurseryName) {
      const slug = dto.nurseryName
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '-')
        .replace(/(^-|-$)/g, '');
      const tenant = await authRepository.createTenant(
        dto.nurseryName,
        slug,
        STARTER_PLAN_ID
      );
      tenantId = tenant.id;
    } else if (dto.role === 'customer') {
      // Default to main nursery tenant for customer if not provided
      tenantId = '33333333-3333-3333-3333-333333333333';
    }

    // 5. Create user
    const user = await authRepository.createUser({
      tenantId,
      roleId: role.id,
      email: userEmail,
      phone: dto.phone,
      passwordHash,
      firstName: dto.firstName || 'Farmer',
      lastName: dto.lastName || 'Grower',
    });

    if (dto.role === 'customer' && tenantId) {
      await authRepository.createCustomerProfile(tenantId, user.id);
    } else if (dto.role === 'owner' && tenantId && dto.nurseryName) {
      await authRepository.createDefaultNurseryAndLocation(tenantId, dto.nurseryName, dto.phone);
    }

    await auditService.log({
      tenantId,
      userId: user.id,
      action: 'auth.register',
      resource: 'users',
      resourceId: user.id,
      details: { role: dto.role },
    });

    logger.info('User registered', { userId: user.id, role: dto.role });

    return {
      userId: user.id,
      email: user.email,
      phone: user.phone,
      role: dto.role,
      tenantId,
    };
  },

  // ──────────────────────────────────────────────────────────────────────────
  // LOGIN
  // ──────────────────────────────────────────────────────────────────────────
  async login(dto: LoginDtoType, deviceInfo: object = {}) {
    const identifier = (dto.email || dto.phone)?.trim();
    if (!identifier) {
      throw new UnauthorizedError('Please enter your mobile number or email');
    }

    const user = await authRepository.findByPhoneOrEmail(identifier);
    if (!user) {
      throw new UnauthorizedError('Invalid mobile number/email or PIN/password');
    }

    if (user.status !== 'active') {
      throw new UnauthorizedError('Account is disabled. Contact support.');
    }

    const secret = dto.password || dto.pin;
    if (!secret) {
      throw new UnauthorizedError('Please enter your 6-digit PIN or password');
    }

    const passwordMatch = await bcrypt.compare(secret, user.password_hash);

    if (!passwordMatch) {
      throw new UnauthorizedError('Invalid mobile number/email or PIN/password');
    }

    // MFA check (if enabled)
    if (user.mfa_enabled) {
      if (!dto.mfaCode) {
        return { requiresMfa: true };
      }
      if (!user.mfa_secret || !verifyTotp(user.mfa_secret, dto.mfaCode)) {
        throw new UnauthorizedError('Invalid multi-factor authentication code');
      }
    }

    const tokens = await authService._issueTokenPair(user, deviceInfo);
    logger.info('User logged in', { userId: user.id, role: user.role_name });
    return {
      ...tokens,
      requiresMfa: false,
      user: {
        id: user.id,
        role: user.role_name,
        firstName: user.first_name,
        lastName: user.last_name,
        email: user.email,
        phone: user.phone,
        tenantId: user.tenant_id,
      },
    };
  },

  // ──────────────────────────────────────────────────────────────────────────
  // REFRESH TOKEN
  // ──────────────────────────────────────────────────────────────────────────
  async refreshToken(dto: RefreshTokenDtoType, deviceInfo: object = {}) {
    let payload: JwtPayload;
    try {
      payload = jwt.verify(
        dto.refreshToken,
        config.jwt.refreshSecret
      ) as JwtPayload;
    } catch {
      throw new UnauthorizedError('Invalid or expired refresh token');
    }

    // Hash the incoming token and find valid session
    const tokenHash = crypto
      .createHash('sha256')
      .update(dto.refreshToken)
      .digest('hex');

    const session = await authRepository.findValidSession(payload.userId, tokenHash);
    if (!session) {
      throw new UnauthorizedError('Session expired or revoked. Please log in again.');
    }

    // Rotate: revoke old session
    await authRepository.revokeSession(session.id);

    // Re-fetch user
    const user = await authRepository.findById(payload.userId);
    if (!user || user.status !== 'active') {
      throw new UnauthorizedError('Account unavailable');
    }

    return authService._issueTokenPair(user, deviceInfo);
  },

  // ──────────────────────────────────────────────────────────────────────────
  // LOGOUT
  // ──────────────────────────────────────────────────────────────────────────
  async logout(userId: string, refreshToken: string | undefined, accessJti: string) {
    // Revoke access token by adding its JTI to Redis blocklist
    const accessTtlSec = 15 * 60; // 15 min
    await redis.set(REDIS_KEYS.revokedToken(accessJti), '1', accessTtlSec);

    if (refreshToken) {
      const tokenHash = crypto
        .createHash('sha256')
        .update(refreshToken)
        .digest('hex');
      const session = await authRepository.findValidSession(userId, tokenHash);
      if (session) {
        await authRepository.revokeSession(session.id);
      }
    }

    await auditService.log({
      userId,
      action: 'auth.logout',
      resource: 'sessions',
    });

    logger.info('User logged out', { userId });
  },

  async getProfile(userId: string) {
    const user = await authRepository.findById(userId);
    if (!user) throw new NotFoundError('User');
    return {
      userId: user.id,
      roleName: user.role_name,
      tenantId: user.tenant_id,
      firstName: user.first_name,
      lastName: user.last_name,
      email: user.email,
      phone: user.phone,
    };
  },

  async updateProfile(userId: string, dto: UpdateProfileDtoType) {
    const updated = await authRepository.updateProfile(userId, dto);
    if (!updated) throw new NotFoundError('User');
    await auditService.log({
      tenantId: updated.tenant_id,
      userId,
      action: 'auth.profile_update',
      resource: 'users',
      resourceId: userId,
    });
    return this.getProfile(userId);
  },

  async forgotPassword(dto: ForgotPasswordDtoType) {
    const identifier = (dto.email || dto.phone)?.trim();
    if (!identifier) throw new ValidationError('Email or phone is required');

    const user = await authRepository.findByPhoneOrEmail(identifier);
    if (!user) {
      // Do not leak account existence
      return { message: 'If an account matches, reset instructions have been generated.' };
    }

    const rawToken = crypto.randomBytes(24).toString('hex');
    const tokenHash = crypto.createHash('sha256').update(rawToken).digest('hex');
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000);

    await authRepository.createPasswordResetToken(user.id, tokenHash, expiresAt);
    await auditService.log({
      tenantId: user.tenant_id,
      userId: user.id,
      action: 'auth.forgot_password',
      resource: 'users',
      resourceId: user.id,
    });

    return {
      message: 'Password reset token generated.',
      ...(config.app.isDev ? { resetToken: rawToken } : {}),
    };
  },

  async resetPassword(dto: ResetPasswordDtoType) {
    const tokenHash = crypto.createHash('sha256').update(dto.token.trim()).digest('hex');
    const resetRecord = await authRepository.findValidPasswordReset(tokenHash);
    if (!resetRecord) {
      throw new ValidationError('Invalid or expired password reset token');
    }

    const newHash = await bcrypt.hash(dto.newPassword, BCRYPT_ROUNDS);
    await authRepository.updatePassword(resetRecord.user_id, newHash);
    await authRepository.markPasswordResetUsed(resetRecord.id);
    await authRepository.revokeAllUserSessions(resetRecord.user_id);

    await auditService.log({
      userId: resetRecord.user_id,
      action: 'auth.reset_password',
      resource: 'users',
      resourceId: resetRecord.user_id,
    });

    return { reset: true };
  },

  async changePassword(userId: string, dto: ChangePasswordDtoType) {
    const user = await authRepository.findById(userId);
    if (!user) throw new NotFoundError('User');

    const matches = await bcrypt.compare(dto.currentPassword, user.password_hash);
    if (!matches) {
      throw new UnauthorizedError('Current password is incorrect');
    }

    const newHash = await bcrypt.hash(dto.newPassword, BCRYPT_ROUNDS);
    await authRepository.updatePassword(userId, newHash);
    await authRepository.revokeAllUserSessions(userId);

    await auditService.log({
      tenantId: user.tenant_id,
      userId,
      action: 'auth.change_password',
      resource: 'users',
      resourceId: userId,
    });

    return { changed: true };
  },

  // ──────────────────────────────────────────────────────────────────────────
  // OTP — Generate & store
  // ──────────────────────────────────────────────────────────────────────────
  async sendOtp(phone: string): Promise<string> {
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    await redis.set(REDIS_KEYS.otpCode(phone), otp, 300); // 5 min TTL
    logger.info('OTP generated', { phone: phone.slice(-4) });
    // In production: dispatch via SMS queue
    return otp; // Only return in dev for testing
  },

  async verifyOtp(phone: string, otp: string): Promise<boolean> {
    const stored = await redis.get(REDIS_KEYS.otpCode(phone));
    if (!stored || stored !== otp) return false;
    await redis.del(REDIS_KEYS.otpCode(phone));
    return true;
  },

  // ──────────────────────────────────────────────────────────────────────────
  // INTERNAL: Issue access + refresh token pair
  // ──────────────────────────────────────────────────────────────────────────
  async _issueTokenPair(
    user: {
      id: string;
      tenant_id: string | null;
      role_id: string;
      role_name: string;
    },
    deviceInfo: object
  ) {
    const jti = uuidv4();

    const jwtPayload: Omit<JwtPayload, 'jti'> = {
      userId: user.id,
      tenantId: user.tenant_id,
      roleId: user.role_id,
      roleName: user.role_name,
    };

    const accessToken = jwt.sign(
      { ...jwtPayload, jti },
      config.jwt.accessSecret,
      { expiresIn: config.jwt.accessExpiresIn as jwt.SignOptions['expiresIn'] }
    );

    const refreshToken = jwt.sign(
      { ...jwtPayload, jti: uuidv4() },
      config.jwt.refreshSecret,
      { expiresIn: config.jwt.refreshExpiresIn as jwt.SignOptions['expiresIn'] }
    );

    // Store hashed refresh token in sessions table
    const tokenHash = crypto
      .createHash('sha256')
      .update(refreshToken)
      .digest('hex');

    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 30);

    await authRepository.createSession({
      userId: user.id,
      refreshTokenHash: tokenHash,
      deviceInfo,
      expiresAt,
    });

    return { accessToken, refreshToken };
  },
};
