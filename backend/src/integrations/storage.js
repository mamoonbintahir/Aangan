const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { env } = require('../config/env');

let cloudinary = null;
if (env.cloudinaryUrl) {
  cloudinary = require('cloudinary').v2;
  // The SDK reads CLOUDINARY_URL from the environment.
  cloudinary.config({ secure: true });
}

const EXT = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp', 'image/heic': 'heic' };

/** Detects real image type from magic bytes (don't trust the client mimetype). */
function sniffImage(buf) {
  if (buf.length < 12) return null;
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'image/jpeg';
  if (buf.slice(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'image/png';
  if (buf.slice(0, 4).toString() === 'RIFF' && buf.slice(8, 12).toString() === 'WEBP') return 'image/webp';
  if (buf.slice(4, 12).toString().startsWith('ftyphei') || buf.slice(4, 12).toString().startsWith('ftypmif')) return 'image/heic';
  return null;
}

/**
 * Stores an image and returns its public URL.
 * Cloudinary when configured (resized to max 1600px, auto quality),
 * otherwise local disk under UPLOAD_DIR (development only).
 */
async function storeImage(buffer, { folder = 'misc', baseUrl }) {
  const mime = sniffImage(buffer);
  if (!mime) {
    const err = new Error('unsupported_image');
    err.code = 'unsupported_image';
    throw err;
  }
  if (cloudinary) {
    const result = await new Promise((resolve, reject) => {
      const stream = cloudinary.uploader.upload_stream(
        {
          folder: `aangan/${folder}`,
          resource_type: 'image',
          transformation: [{ width: 1600, height: 1600, crop: 'limit' }, { quality: 'auto', fetch_format: 'auto' }],
        },
        (error, res) => (error ? reject(error) : resolve(res)),
      );
      stream.end(buffer);
    });
    return result.secure_url;
  }
  const dir = path.resolve(env.uploadDir, folder);
  await fs.promises.mkdir(dir, { recursive: true });
  const name = `${crypto.randomUUID()}.${EXT[mime]}`;
  await fs.promises.writeFile(path.join(dir, name), buffer);
  const base = env.publicBaseUrl || baseUrl;
  return `${base}/uploads/${folder}/${name}`;
}

module.exports = { storeImage, sniffImage, usingCloudinary: () => Boolean(cloudinary) };
