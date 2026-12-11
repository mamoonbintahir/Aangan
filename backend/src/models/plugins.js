/** Clean JSON output: `id` instead of `_id`, no `__v`, optional hidden fields. */
function toJsonPlugin(schema, options = {}) {
  const hidden = options.hidden || [];
  schema.set('toJSON', {
    virtuals: true,
    versionKey: false,
    transform: (_doc, ret) => {
      ret.id = String(ret._id);
      delete ret._id;
      for (const h of hidden) delete ret[h];
      return ret;
    },
  });
}

module.exports = { toJsonPlugin };
