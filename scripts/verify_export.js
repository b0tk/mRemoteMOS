// Verificación independiente: descifra un confCons.xml exportado por mremoteMOS como lo haría mRemoteNG (BouncyCastle AES-GCM).
const c = require('crypto'), fs = require('fs');
const [file, pw] = process.argv.slice(2);
const xml = fs.readFileSync(file, 'utf8');
const iter = +xml.match(/KdfIterations="(\d+)"/)[1];
const dec = (b64) => { const d = Buffer.from(b64, 'base64'); const salt = d.subarray(0, 16), nonce = d.subarray(16, 32);
  const tag = d.subarray(d.length - 16), ct = d.subarray(32, d.length - 16);
  const key = c.pbkdf2Sync(Buffer.from(pw, 'latin1'), salt, iter, 32, 'sha1');
  const de = c.createDecipheriv('aes-256-gcm', key, nonce); de.setAAD(salt); de.setAuthTag(tag);
  return Buffer.concat([de.update(ct), de.final()]).toString('utf8'); };
console.log('Protected =>', dec(xml.match(/Protected="([^"]+)"/)[1]));
for (const m of xml.matchAll(/Name="([^"]+)"[^>]*? Password="([^"]+)"/g)) console.log(m[1], '=>', dec(m[2]));
