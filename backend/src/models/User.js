const { Schema, model } = require('mongoose');
const { toJsonPlugin } = require('./plugins');

const userSchema = new Schema(
  {
    firebaseUid: { type: String, index: { unique: true, sparse: true } },
    // Contact number shown on listings (E.164). Entered by the user; with
    // Google sign-in it is not SMS-verified.
    phone: { type: String, index: true },
    authEmail: { type: String, lowercase: true, trim: true }, // from Google sign-in, private
    name: { type: String, trim: true, maxlength: 40, default: '' },
    city: { type: String, trim: true, maxlength: 60 },
    interest: { type: String, enum: ['birds', 'livestock', 'both'] },
    language: { type: String, enum: ['en', 'ur'], default: 'ur' },
    onboardingDone: { type: Boolean, default: false },
    locationAllowed: { type: Boolean, default: false },
    role: { type: String, enum: ['user', 'moderator', 'admin'], default: 'user', index: true },
    status: { type: String, enum: ['active', 'suspended'], default: 'active', index: true },
    // Staff accounts (admin panel) sign in with email + password.
    email: { type: String, lowercase: true, trim: true, index: { unique: true, sparse: true } },
    passwordHash: { type: String, select: false },
    fcmTokens: { type: [String], default: [], select: false },
    blockedUsers: [{ type: Schema.Types.ObjectId, ref: 'User' }],
    notificationPrefs: {
      reminders: { type: Boolean, default: true },
      weather: { type: Boolean, default: false },
      market: { type: Boolean, default: false },
    },
    lastSeenAt: Date,
  },
  { timestamps: true },
);

toJsonPlugin(userSchema, { hidden: ['passwordHash', 'fcmTokens', 'firebaseUid', 'blockedUsers', 'authEmail'] });

module.exports = model('User', userSchema);
