const { Schema, model } = require('mongoose');

/** Key/value settings editable from the admin panel (AI config, blocklist…). */
const settingSchema = new Schema(
  {
    key: { type: String, required: true, unique: true },
    value: { type: Schema.Types.Mixed },
  },
  { timestamps: true },
);

module.exports = model('Setting', settingSchema);
