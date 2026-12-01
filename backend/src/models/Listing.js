const { Schema, model } = require('mongoose');
const { toJsonPlugin } = require('./plugins');

const listingSchema = new Schema(
  {
    seller: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    title: { type: String, required: true, trim: true, minlength: 2, maxlength: 70 },
    categoryKey: { type: String, required: true, index: true },
    group: { type: String, enum: ['birds', 'livestock'], required: true },
    breed: { type: String, trim: true, maxlength: 60 },
    age: { type: String, trim: true, maxlength: 40 }, // seller-provided text
    quantity: { type: Number, min: 1, max: 10000, default: 1 },
    price: { type: Number, min: 0, max: 100000000, required: true }, // PKR
    city: { type: String, required: true, trim: true, index: true },
    description: { type: String, trim: true, maxlength: 1000, default: '' },
    photos: { type: [String], default: [], validate: (v) => v.length <= 6 },
    type: { type: String, enum: ['sale', 'wanted'], default: 'sale' },
    status: { type: String, enum: ['draft', 'active', 'sold', 'removed'], default: 'active', index: true },
    removedReason: String,
    reportCount: { type: Number, default: 0 },
    publishedAt: Date,
  },
  { timestamps: true },
);

listingSchema.index({ status: 1, createdAt: -1 });
listingSchema.index({ status: 1, categoryKey: 1, city: 1, price: 1 });
listingSchema.index({ title: 'text', breed: 'text', description: 'text' });

toJsonPlugin(listingSchema);

module.exports = model('Listing', listingSchema);
