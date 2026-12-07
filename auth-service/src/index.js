import express from "express";
import cookieParser from "cookie-parser";
import mongoose from "mongoose";
import bcrypt from "bcryptjs";
import { createClient } from "redis";
import crypto from "crypto";

// ---------------------------------------------------------------------------
// Configuration (12-factor : tout vient des variables d'environnement)
// ---------------------------------------------------------------------------
const PORT = process.env.PORT || 4000;
const MONGO_URL = process.env.MONGO_URL || "mongodb://localhost:27017/todo";
const REDIS_URL = process.env.REDIS_URL || "redis://localhost:6379";
// Durée de vie d'une session (secondes) — partagée avec le task-service.
const SESSION_TTL = parseInt(process.env.SESSION_TTL || "3600", 10);
// Préfixe de clé de session dans Redis. C'est le CONTRAT partagé avec Spring Boot.
const SESSION_PREFIX = "session:";

// ---------------------------------------------------------------------------
// Modèle utilisateur (MongoDB / Mongoose)
// ---------------------------------------------------------------------------
const userSchema = new mongoose.Schema(
  {
    username: { type: String, required: true, unique: true, trim: true },
    passwordHash: { type: String, required: true },
  },
  { timestamps: true }
);
const User = mongoose.model("User", userSchema);

// ---------------------------------------------------------------------------
// Client Redis (store de session déporté)
// ---------------------------------------------------------------------------
const redis = createClient({ url: REDIS_URL });
redis.on("error", (err) => console.error("[redis] erreur", err));

// ---------------------------------------------------------------------------
// Application Express
// ---------------------------------------------------------------------------
const app = express();
app.use(express.json());
app.use(cookieParser());

const isProd = process.env.NODE_ENV === "production";
const cookieOptions = {
  httpOnly: true,
  sameSite: "lax",
  secure: false, // passer à true derrière HTTPS
  maxAge: SESSION_TTL * 1000,
  path: "/",
};

// Crée une session dans Redis et renvoie l'identifiant de session (sid).
async function createSession(user) {
  const sid = crypto.randomUUID();
  const payload = JSON.stringify({
    userId: user._id.toString(),
    username: user.username,
  });
  // La valeur est un JSON que le task-service Spring Boot sait relire.
  await redis.set(SESSION_PREFIX + sid, payload, { EX: SESSION_TTL });
  return sid;
}

// --- Santé (utilisée par le healthcheck Docker et le pipeline) -------------
app.get("/health", (_req, res) => res.json({ status: "ok", service: "auth-service" }));

// --- Inscription -----------------------------------------------------------
app.post("/auth/register", async (req, res) => {
  const { username, password } = req.body || {};
  if (!username || !password) {
    return res.status(400).json({ error: "username et password requis" });
  }
  const existing = await User.findOne({ username });
  if (existing) {
    return res.status(409).json({ error: "nom d'utilisateur déjà pris" });
  }
  const passwordHash = await bcrypt.hash(password, 10);
  const user = await User.create({ username, passwordHash });
  const sid = await createSession(user);
  res.cookie("sid", sid, cookieOptions);
  res.status(201).json({ id: user._id, username: user.username });
});

// --- Connexion -------------------------------------------------------------
app.post("/auth/login", async (req, res) => {
  const { username, password } = req.body || {};
  if (!username || !password) {
    return res.status(400).json({ error: "username et password requis" });
  }
  const user = await User.findOne({ username });
  if (!user || !(await bcrypt.compare(password, user.passwordHash))) {
    return res.status(401).json({ error: "identifiants invalides" });
  }
  const sid = await createSession(user);
  res.cookie("sid", sid, cookieOptions);
  res.json({ id: user._id, username: user.username });
});

// --- Utilisateur courant ---------------------------------------------------
app.get("/auth/me", async (req, res) => {
  const sid = req.cookies?.sid;
  if (!sid) return res.status(401).json({ error: "non authentifié" });
  const raw = await redis.get(SESSION_PREFIX + sid);
  if (!raw) return res.status(401).json({ error: "session expirée" });
  res.json(JSON.parse(raw));
});

// --- Déconnexion -----------------------------------------------------------
app.post("/auth/logout", async (req, res) => {
  const sid = req.cookies?.sid;
  if (sid) await redis.del(SESSION_PREFIX + sid);
  res.clearCookie("sid", { path: "/" });
  res.json({ status: "déconnecté" });
});

// ---------------------------------------------------------------------------
// Démarrage
// ---------------------------------------------------------------------------
async function start() {
  await mongoose.connect(MONGO_URL);
  console.log("[mongo] connecté à", MONGO_URL);
  await redis.connect();
  console.log("[redis] connecté à", REDIS_URL);
  app.listen(PORT, () => console.log(`[auth-service] à l'écoute sur le port ${PORT}`));
}

start().catch((err) => {
  console.error("Échec du démarrage de l'auth-service", err);
  process.exit(1);
});
