// PM2: la API lee la configuracion del archivo .env de esta carpeta.
module.exports = {
  apps: [
    {
      name: 'aleer-api',
      script: './aleer-api',
      interpreter: 'none',
      cwd: __dirname,
      max_restarts: 10,
      restart_delay: 3000,
    },
  ],
};
