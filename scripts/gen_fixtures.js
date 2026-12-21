// Genera fixtures confCons.xml realistas (estructura mRemoteNG 1.76/1.77) con cifrado independiente (Node).
const c = require('crypto'); const fs = require('fs'); const path = require('path');
const salt = Buffer.alloc(16, 7), nonce = Buffer.alloc(16, 9), iv = Buffer.alloc(16, 5);
const gcm = (pw, pt, it) => { if (!pt) return '';
  const key = c.pbkdf2Sync(Buffer.from(pw, 'latin1'), salt, it, 32, 'sha1');
  const ci = c.createCipheriv('aes-256-gcm', key, nonce); ci.setAAD(salt);
  const ct = Buffer.concat([ci.update(pt, 'utf8'), ci.final()]);
  return Buffer.concat([salt, nonce, ct, ci.getAuthTag()]).toString('base64'); };
const cbc = (pw, pt) => { if (!pt) return '';
  const key = c.createHash('md5').update(pw, 'utf8').digest();
  const ci = c.createCipheriv('aes-128-cbc', key, iv);
  return Buffer.concat([iv, ci.update(pt, 'utf8'), ci.final()]).toString('base64'); };
const out = process.argv[2];
const inh = (on) => ['Description','Icon','Panel','Username','Password','Domain','Port','Protocol','PuttySession','Colors','Resolution']
  .map(k => `Inherit${k}="${on.includes(k)}"`).join(' ');
function body(enc, T) {
  return `
    <Node Name="Cisco Core" Type="Container" Expanded="${T}" Descr="Core switches" Icon="mRemoteNG" Panel="General" Id="f-core" Username="netadmin" Domain="" Password="${enc('Cisc0Core!')}" Hostname="" Protocol="SSH2" PuttySession="Default Settings" Port="22" ConnectToConsole="false" UseCredSsp="true" RenderingEngine="IE" Colors="Colors16Bit" Resolution="FitToWindow" AutomaticResize="true" CacheBitmaps="false" ${inh([])}>
        <Node Name="SW-CORE-01" Type="Connection" Descr="Catalyst 9500" Icon="Switch" Panel="General" Id="c-sw1" Username="" Domain="" Password="" Hostname="10.10.0.1" Protocol="SSH2" PuttySession="Default Settings" Port="22" UserField="rack-A1" MacAddress="00:11:22:33:44:55" SomeFutureAttribute="keepme" ${inh(['Username','Password'])} />
        <Node Name="Lab Legacy" Type="Container" Expanded="false" Descr="" Icon="mRemoteNG" Panel="Lab" Id="f-lab" Username="" Domain="" Password="" Hostname="" Protocol="Telnet" PuttySession="Default Settings" Port="23" ${inh(['Username','Password'])}>
            <Node Name="R-2811" Type="Connection" Descr="Old router" Icon="Router" Panel="General" Id="c-r2811" Username="" Domain="" Password="" Hostname="192.168.1.254" Protocol="Telnet" PuttySession="Default Settings" Port="23" ${inh(['Username','Password','Panel'])} />
        </Node>
    </Node>
    <Node Name="ASDM FW" Type="Connection" Descr="" Icon="Firewall" Panel="General" Id="c-asa" Username="admin" Domain="" Password="${enc('Asa#2026')}" Hostname="10.0.0.254" Protocol="HTTPS" PuttySession="Default Settings" Port="443" ${inh([])} />
    <Node Name="WinJump" Type="Connection" Descr="" Icon="mRemoteNG" Panel="General" Id="c-rdp" Username="jdoe" Domain="CORP" Password="${enc('Rdp pass ñ')}" Hostname="jump.corp.local" Protocol="RDP" PuttySession="Default Settings" Port="3389" Resolution="Res1920x1080" Colors="Colors32Bit" RedirectClipboard="true" ${inh([])} />`;
}
const hdr = '<?xml version="1.0" encoding="utf-8"?>\n';
fs.mkdirSync(out, { recursive: true });
// 1) GCM por defecto
let e = p => gcm('mR3m', p, 1000);
fs.writeFileSync(path.join(out, 'gcm_default.xml'), hdr + `<mrng:Connections xmlns:mrng="http://mremoteng.org" Name="Connections" Export="false" EncryptionEngine="AES" BlockCipherMode="GCM" KdfIterations="1000" FullFileEncryption="false" Protected="${e('ThisIsNotProtected')}" ConfVersion="2.6">${body(e, 'true')}\n</mrng:Connections>\n`);
// 2) GCM con contraseña maestra
e = p => gcm('S3cr3t!', p, 10000);
fs.writeFileSync(path.join(out, 'gcm_master.xml'), hdr + `<mrng:Connections xmlns:mrng="http://mremoteng.org" Name="Connections" Export="false" EncryptionEngine="AES" BlockCipherMode="GCM" KdfIterations="10000" FullFileEncryption="false" Protected="${e('ThisIsProtected')}" ConfVersion="2.7">${body(e, 'true')}\n</mrng:Connections>\n`);
// 3) Legacy 2.5 Rijndael, booleanos True/False, sin namespace
e = p => cbc('mR3m', p);
fs.writeFileSync(path.join(out, 'legacy_25.xml'), hdr + `<Connections Name="Connections" Export="False" Protected="${e('ThisIsNotProtected')}" ConfVersion="2.5">${body(e, 'True').replace(/="true"/g,'="True"').replace(/="false"/g,'="False"')}\n</Connections>\n`);
// 4) Full file encryption
e = p => gcm('mR3m', p, 1000);
fs.writeFileSync(path.join(out, 'gcm_fullfile.xml'), hdr + `<mrng:Connections xmlns:mrng="http://mremoteng.org" Name="Connections" Export="false" EncryptionEngine="AES" BlockCipherMode="GCM" KdfIterations="1000" FullFileEncryption="true" Protected="${e('ThisIsNotProtected')}" ConfVersion="2.6">${gcm('mR3m', body(e,'true'), 1000)}</mrng:Connections>\n`);
console.log('ok');
