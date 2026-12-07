import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// En développement (npm run dev), on proxifie vers les back-ends locaux.
// En production, c'est Nginx qui assure ce routage (voir nginx.conf).
export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      "/auth": "http://localhost:4000",
      "/api": "http://localhost:8080",
    },
  },
});
