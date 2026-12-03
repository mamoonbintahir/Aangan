// Smaller collections defined together. User and Listing have their own files.
const { Schema, model } = require('mongoose');
const { toJsonPlugin } = require('./plugins');

const ref = (name, required = true) => ({ type: Schema.Types.ObjectId, ref: name, required, index: true });

// --- My Animals (private) ---
const animalSchema = new Schema(
  {
    owner: ref('User'),
    categoryKey: { type: String, required: true },
    breed: { type: String, trim: true, maxlength: 60 },
    name: { type: String, trim: true, maxlength: 40 },
    photo: String,
    quantity: { type: Number, min: 1, max: 10000, default: 1 },
    sex: { type: String, enum: ['male', 'female', 'mixed', 'unknown'], default: 'unknown' },
    birthDate: Date, // exact or estimated from the age the owner entered
    age: { type: String, trim: true, maxlength: 40 }, // legacy free text
    acquiredOn: Date,
    notes: { type: String, trim: true, maxlength: 2000 },
  },
  { timestamps: true },
);
toJsonPlugin(animalSchema);

// --- Breeding records (births for livestock, clutches for birds) ---
const breedingSchema = new Schema(
  {
    owner: ref('User'),
    animal: ref('Animal'),
    kind: { type: String, enum: ['birth', 'clutch'], required: true },
    startDate: { type: Date, required: true }, // mating/insemination date, or laying/incubation start
    method: { type: String, enum: ['natural', 'ai'], default: 'natural' }, // ai = artificial insemination (semen)
    sireName: { type: String, trim: true, maxlength: 60 },
    sireBreed: { type: String, trim: true, maxlength: 60 },
    semenCode: { type: String, trim: true, maxlength: 60 },
    eggs: { type: Number, min: 0, max: 40 },
    expectedDate: Date,
    expectedMin: Date,
    expectedMax: Date,
    status: { type: String, enum: ['expecting', 'done', 'failed'], default: 'expecting', index: true },
    outcomeDate: Date,
    youngCount: { type: Number, min: 0, max: 40 }, // born alive / hatched
    males: { type: Number, min: 0, max: 40 },
    females: { type: Number, min: 0, max: 40 },
    photos: { type: [String], default: [], validate: (v) => v.length <= 6 },
    notes: { type: String, trim: true, maxlength: 1000 },
  },
  { timestamps: true },
);
breedingSchema.index({ owner: 1, status: 1, expectedDate: 1 });
toJsonPlugin(breedingSchema);

// --- Community feed ---
const postSchema = new Schema(
  {
    author: ref('User'),
    text: { type: String, trim: true, maxlength: 2000, default: '' },
    photos: { type: [String], default: [], validate: (v) => v.length <= 6 },
    // Snapshot of a shared animal (the animal record itself stays private).
    animal: {
      name: String,
      categoryKey: String,
      breed: String,
      sex: String,
      birthDate: Date,
      quantity: Number,
      photo: String,
      births: Number,
      avgYoung: Number,
      kind: String,
    },
    likeCount: { type: Number, default: 0 },
    commentCount: { type: Number, default: 0 },
    reportCount: { type: Number, default: 0 },
    status: { type: String, enum: ['active', 'removed'], default: 'active', index: true },
  },
  { timestamps: true },
);
postSchema.index({ status: 1, createdAt: -1 });
toJsonPlugin(postSchema);

const postLikeSchema = new Schema({ post: ref('Post'), user: ref('User') }, { timestamps: true });
postLikeSchema.index({ post: 1, user: 1 }, { unique: true });

const commentSchema = new Schema(
  {
    post: ref('Post'),
    author: ref('User'),
    text: { type: String, required: true, trim: true, maxlength: 1000 },
    status: { type: String, enum: ['active', 'removed'], default: 'active' },
  },
  { timestamps: true },
);
commentSchema.index({ post: 1, createdAt: 1 });
toJsonPlugin(commentSchema);

// --- Reminders (user-created only) ---
const reminderSchema = new Schema(
  {
    owner: ref('User'),
    animal: ref('Animal', false),
    title: { type: String, required: true, trim: true, maxlength: 60 },
    at: { type: Date, required: true },
    repeat: { type: String, enum: ['none', 'daily', 'weekly', 'monthly'], default: 'none' },
    enabled: { type: Boolean, default: true },
    nextRunAt: { type: Date, index: true },
    lastSentAt: Date,
  },
  { timestamps: true },
);
toJsonPlugin(reminderSchema, { hidden: ['nextRunAt', 'lastSentAt'] });

// --- Saved listings ---
const savedListingSchema = new Schema(
  { user: ref('User'), listing: ref('Listing') },
  { timestamps: true },
);
savedListingSchema.index({ user: 1, listing: 1 }, { unique: true });
toJsonPlugin(savedListingSchema);

// --- Saved space designs ---
const savedDesignSchema = new Schema(
  {
    owner: ref('User'),
    input: { type: Schema.Types.Mixed, required: true },
    plan: { type: Schema.Types.Mixed, required: true },
  },
  { timestamps: true },
);
toJsonPlugin(savedDesignSchema);

// --- Reports ---
const reportSchema = new Schema(
  {
    reporter: ref('User'),
    targetType: { type: String, enum: ['listing', 'user', 'post', 'comment'], required: true },
    targetId: { type: Schema.Types.ObjectId, required: true, index: true },
    reason: {
      type: String,
      enum: ['scam', 'prohibited_species', 'welfare', 'wrong_info', 'offensive', 'other'],
      required: true,
    },
    details: { type: String, maxlength: 500 },
    status: { type: String, enum: ['open', 'actioned', 'dismissed'], default: 'open', index: true },
    resolvedBy: ref('User', false),
    resolution: String,
  },
  { timestamps: true },
);
reportSchema.index({ reporter: 1, targetId: 1 }, { unique: true });
toJsonPlugin(reportSchema);

// --- AI conversations (private) ---
const messageSchema = new Schema(
  {
    role: { type: String, enum: ['user', 'assistant'], required: true },
    text: { type: String, required: true, maxlength: 8000 },
    imageUrl: String,
    viaVoice: { type: Boolean, default: false },
    urgent: { type: Boolean, default: false },
    createdAt: { type: Date, default: Date.now },
  },
  { _id: true },
);
messageSchema.set('toJSON', {
  versionKey: false,
  transform: (_d, r) => {
    r.id = String(r._id);
    delete r._id;
    return r;
  },
});
const conversationSchema = new Schema(
  {
    owner: ref('User'),
    animal: ref('Animal', false),
    title: { type: String, default: '', maxlength: 80 },
    messages: { type: [messageSchema], default: [] },
  },
  { timestamps: true },
);
conversationSchema.index({ owner: 1, updatedAt: -1 });
toJsonPlugin(conversationSchema);

// --- Curated AI knowledge ---
const knowledgeSchema = new Schema(
  {
    title: { type: String, required: true, maxlength: 140 },
    categories: { type: [String], default: [] }, // category keys, empty = general
    language: { type: String, enum: ['en', 'ur'], default: 'en' },
    body: { type: String, required: true, maxlength: 6000 },
    source: { type: String, maxlength: 300 },
    status: { type: String, enum: ['active', 'draft'], default: 'active' },
  },
  { timestamps: true },
);
knowledgeSchema.index({ title: 'text', body: 'text' });
toJsonPlugin(knowledgeSchema);

// --- Weather cache ---
const weatherCacheSchema = new Schema({
  city: { type: String, required: true, unique: true },
  data: { type: Schema.Types.Mixed, required: true },
  fetchedAt: { type: Date, required: true },
});

// --- Catalog ---
const categorySchema = new Schema(
  {
    key: { type: String, required: true, unique: true },
    group: { type: String, enum: ['birds', 'livestock'], required: true },
    en: { type: String, required: true },
    ur: { type: String, required: true },
    emoji: { type: String, default: '🐾' },
    breeds: { type: [String], default: [] },
    reproDays: { type: Number, min: 1, max: 400 }, // gestation/incubation for admin-added categories
    active: { type: Boolean, default: true },
    order: { type: Number, default: 0 },
  },
  { timestamps: true },
);
toJsonPlugin(categorySchema);

// --- Feedback ---
const feedbackSchema = new Schema(
  {
    user: ref('User', false),
    message: { type: String, required: true, maxlength: 2000 },
    status: { type: String, enum: ['new', 'read'], default: 'new' },
  },
  { timestamps: true },
);
toJsonPlugin(feedbackSchema);

// --- Notification log ---
const notificationSchema = new Schema(
  {
    user: ref('User'),
    type: { type: String, enum: ['reminder', 'weather', 'market', 'social', 'system'], required: true },
    title: String,
    body: String,
    data: Schema.Types.Mixed,
    sentAt: { type: Date, default: Date.now },
    readAt: Date,
  },
  { timestamps: false },
);
notificationSchema.index({ user: 1, sentAt: -1 });
toJsonPlugin(notificationSchema);

module.exports = {
  Animal: model('Animal', animalSchema),
  Breeding: model('Breeding', breedingSchema),
  Post: model('Post', postSchema),
  PostLike: model('PostLike', postLikeSchema),
  Comment: model('Comment', commentSchema),
  Reminder: model('Reminder', reminderSchema),
  SavedListing: model('SavedListing', savedListingSchema),
  SavedDesign: model('SavedDesign', savedDesignSchema),
  Report: model('Report', reportSchema),
  Conversation: model('Conversation', conversationSchema),
  Knowledge: model('Knowledge', knowledgeSchema),
  WeatherCache: model('WeatherCache', weatherCacheSchema),
  Category: model('Category', categorySchema),
  Feedback: model('Feedback', feedbackSchema),
  Notification: model('Notification', notificationSchema),
};
