// Genera vectores de referencia independientes (Node crypto) replicando el formato de mRemoteNG.
// GCM: PBKDF2-HMAC-SHA1(pw, salt16, iter) -> key32 ; AES-256-GCM nonce16, AAD=salt, tag16 ; out = salt|nonce|ct|tag
// Legacy: key = MD5(pw) ; AES-128-CBC PKCS7 ; out = iv|ct
const c = require('crypto');
function gcm(pw, pt, salt, nonce, iter) {
  const key = c.pbkdf2Sync(Buffer.from(pw, 'latin1'), salt, iter, 32, 'sha1');
  const ci = c.createCipheriv('aes-256-gcm', key, nonce, { authTagLength: 16 });
  ci.setAAD(salt);
  const ct = Buffer.concat([ci.update(Buffer.from(pt, 'utf8')), ci.final()]);
  return Buffer.concat([salt, nonce, ct, ci.getAuthTag()]).toString('base64');
}
function cbc(pw, pt, iv) {
  const key = c.createHash('md5').update(Buffer.from(pw, 'utf8')).digest();
  const ci = c.createCipheriv('aes-128-cbc', key, iv);
  return Buffer.concat([iv, ci.update(Buffer.from(pt, 'utf8')), ci.final()]).toString('base64');
}
const salt = Buffer.from('000102030405060708090a0b0c0d0e0f', 'hex');
const nonce = Buffer.from('f0e0d0c0b0a090807060504030201000', 'hex');
const iv = Buffer.from('11223344556677889900aabbccddeeff', 'hex');
const out = {
  gcm_default_notprotected: gcm('mR3m', 'ThisIsNotProtected', salt, nonce, 1000),
  gcm_default_cisco: gcm('mR3m', 'cisco123', salt, nonce, 1000),
  gcm_master_protected: gcm('S3cr3t!', 'ThisIsProtected', salt, nonce, 10000),
  gcm_master_pw: gcm('S3cr3t!', 'Enable$ecret', salt, nonce, 10000),
  gcm_default_unicode: gcm('mR3m', 'contraseña✓', salt, nonce, 1000),
  cbc_default_notprotected: cbc('mR3m', 'ThisIsNotProtected', iv),
  cbc_default_pw: cbc('mR3m', 'legacyPass', iv),
  cbc_master_pw: cbc('S3cr3t!', 'legacyMaster', iv),
};
if (process.argv[2] === 'fulldoc') {
  // contenido completo cifrado (FullFileEncryption)
  const inner = '<Node Name="R1" Type="Connection" Hostname="10.0.0.1" Protocol="SSH2" Port="22" Username="admin" Password="' + gcm('mR3m','pw1',salt,nonce,1000) + '" Id="a1" />';
  console.log(gcm('mR3m', inner, salt, nonce, 1000));
} else console.log(JSON.stringify(out, null, 2));
