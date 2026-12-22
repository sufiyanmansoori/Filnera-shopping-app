jest.mock('nodemailer', () => ({
  createTransport: jest.fn(),
}));

const emailService = require('../../../src/services/notification/email.service');
const smsService = require('../../../src/services/notification/sms.service');
const nodemailer = require('nodemailer');

describe('notification service setup checks', () => {
  const keys = [
    'SMTP_USER',
    'SMTP_PASS',
    'SMTP_HOST',
    'SMTP_PORT',
    'SMTP_FROM',
    'EMAIL_USER',
    'EMAIL_PASS',
    'EMAIL_HOST',
    'EMAIL_PORT',
    'EMAIL_FROM',
    'ORDER_NOTIFICATIONS_ENABLED',
    'TWILIO_ACCOUNT_SID',
    'TWILIO_AUTH_TOKEN',
    'TWILIO_FROM_NUMBER',
    'TWILIO_PHONE_NUMBER',
  ];
  let originalValues;

  beforeEach(() => {
    nodemailer.createTransport.mockReset();
    originalValues = keys.map((key) => process.env[key]);
    keys.forEach((key) => delete process.env[key]);
  });

  afterEach(() => {
    keys.forEach((key, index) => {
      if (originalValues[index] === undefined) delete process.env[key];
      else process.env[key] = originalValues[index];
    });
  });

  test('reports unconfigured email and SMS as skipped, without network sends', async () => {
    await expect(
      emailService.sendEmail({
        to: 'customer@example.test',
        subject: 'Order confirmed',
        text: 'Order confirmed',
      })
    ).resolves.toMatchObject({ status: 'skipped' });
    await expect(
      smsService.sendSms({
        to: '+15555550123',
        message: 'Order confirmed',
      })
    ).resolves.toMatchObject({ status: 'skipped' });
  });

  test('does not send an email without a destination when SMTP is configured', async () => {
    process.env.SMTP_USER = 'filnera@example.test';
    process.env.SMTP_PASS = 'test-only';
    await expect(
      emailService.sendEmail({
        to: '',
        subject: 'Order confirmed',
        text: 'Order confirmed',
      })
    ).resolves.toMatchObject({ status: 'skipped' });
  });

  test('normalizes Gmail app passwords and requires TLS for SMTP', async () => {
    process.env.SMTP_USER = 'filnera@example.test';
    process.env.SMTP_PASS = 'abcd efgh ijkl mnop';
    const sendMail = jest.fn().mockResolvedValue({ messageId: 'message-1' });
    nodemailer.createTransport.mockReturnValue({ sendMail });

    await expect(
      emailService.sendEmail({
        to: 'customer@example.test',
        subject: 'Order confirmed',
        text: 'Order confirmed',
      })
    ).resolves.toMatchObject({ status: 'sent', messageId: 'message-1' });

    expect(nodemailer.createTransport).toHaveBeenCalledWith(
      expect.objectContaining({
        host: 'smtp.gmail.com',
        secure: false,
        requireTLS: true,
        auth: {
          user: 'filnera@example.test',
          pass: 'abcdefghijklmnop',
        },
      })
    );
    expect(sendMail).toHaveBeenCalledTimes(1);
  });

  test('normalizes Indian mobile numbers for Twilio delivery', () => {
    expect(smsService.normalizePhoneNumber('9628190680')).toBe('+919628190680');
    expect(smsService.normalizePhoneNumber('+919628190680')).toBe('+919628190680');
    expect(() => smsService.normalizePhoneNumber('123')).toThrow(
      'Phone number must be a valid international number.'
    );
  });

  test('preserves Twilio provider error codes for actionable order diagnostics', async () => {
    process.env.TWILIO_ACCOUNT_SID = 'ACtest';
    process.env.TWILIO_AUTH_TOKEN = 'test-only';
    process.env.TWILIO_FROM_NUMBER = '+15555550100';
    const originalFetch = global.fetch;
    global.fetch = jest.fn().mockResolvedValue({
      ok: false,
      status: 400,
      json: async () => ({
        code: 21408,
        message: 'Permission to send an SMS has not been enabled for the region.',
      }),
    });

    try {
      await expect(
        smsService.sendSms({
          to: '+919628190680',
          message: 'Order confirmed',
        })
      ).rejects.toMatchObject({ code: 21408, statusCode: 400 });
    } finally {
      global.fetch = originalFetch;
    }
  });

  test('accepts EMAIL_* and TWILIO_PHONE_NUMBER environment aliases', () => {
    process.env.EMAIL_USER = 'filnera@example.test';
    process.env.EMAIL_PASS = 'test-only';
    process.env.TWILIO_ACCOUNT_SID = 'ACtest';
    process.env.TWILIO_AUTH_TOKEN = 'test-only';
    process.env.TWILIO_PHONE_NUMBER = '+15555550100';

    expect(emailService.isConfigured()).toBe(true);
    expect(smsService.isConfigured()).toBe(true);
  });

  test('can pause order notifications without affecting order creation code', async () => {
    process.env.ORDER_NOTIFICATIONS_ENABLED = 'false';
    process.env.EMAIL_USER = 'filnera@example.test';
    process.env.EMAIL_PASS = 'test-only';
    process.env.TWILIO_ACCOUNT_SID = 'ACtest';
    process.env.TWILIO_AUTH_TOKEN = 'test-only';
    process.env.TWILIO_PHONE_NUMBER = '+15555550100';

    await expect(
      emailService.sendEmail({
        to: 'customer@example.test',
        subject: 'Order confirmed',
        text: 'Order confirmed',
      })
    ).resolves.toMatchObject({
      status: 'skipped',
      message: expect.stringContaining('disabled by backend configuration'),
    });
    await expect(
      smsService.sendSms({
        to: '+15555550123',
        message: 'Order confirmed',
      })
    ).resolves.toMatchObject({
      status: 'skipped',
      message: expect.stringContaining('disabled by backend configuration'),
    });
  });
});
