const { SecretsManager } = require("@aws-sdk/client-secrets-manager");
const { Client } = require('pg');

const secretClient = new SecretsManager();

const handler = async (event) => {
  console.log(event);
  const { database_name } = event;

  const secret = await secretClient.getSecretValue({
    SecretId: process.env.SECRET_ARN
  });
  const secretString = JSON.parse(secret.SecretString);
  const { host, port, username, password } = secretString

  const postgresClient = new Client({
    host,
    port,
    user: username,
    password,
    database: 'postgres',
    ssl: { rejectUnauthorized: false }
  });

  await postgresClient.connect();
  await postgresClient.query(`CREATE DATABASE ${database_name};`);
  await postgresClient.end();

  return { database_name };
}

module.exports = {
  handler,
};
