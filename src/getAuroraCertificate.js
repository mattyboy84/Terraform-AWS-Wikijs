const fetch = require("node-fetch");
const forge = require("node-forge");

const handler = async (event) => {
  const { region } = event;

  const res = await fetch(`https://truststore.pki.rds.amazonaws.com/${region}/${region}-bundle.pem`);
  const resStatus = res.status;

  if (resStatus !== 200) {
    throw new Error(`Could not retrieve Aurora certificates for region ${region}`);
  }

  const resBody = await res.text();

  const pemBlocks = resBody.match(/-----BEGIN CERTIFICATE-----[\s\S]*?-----END CERTIFICATE-----/g) || [];

  let validCert = null;

  for (const pem of pemBlocks) {
    try {
      const normalizedPem = pem.replace(/\r\n/g, "\n").trim();
      const cert = forge.pki.certificateFromPem(normalizedPem);

      const sigOid = cert.signatureOid;
      const sigName = forge.pki.oids[sigOid] || cert.signatureAlgorithm || "";

      if (sigName === "sha256WithRSAEncryption") {
        validCert = normalizedPem
          .replace(/-----BEGIN CERTIFICATE-----|-----END CERTIFICATE-----|\r?\n/g, "")
          .trim();
        break;
      }
    } catch (err) {
      console.warn("Skipping invalid certificate:", err.message);
    }
  }

  if (!validCert) {
    throw new Error("No certificate found using sha256WithRSAEncryption");
  }

  console.log("Valid certificate key material:");
  console.log(validCert);

  return { response: validCert };
};

module.exports = { handler };
