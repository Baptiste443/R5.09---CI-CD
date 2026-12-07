import React, { useState } from "react";
import { auth } from "../api.js";

export default function Login({ onAuth }) {
  const [mode, setMode] = useState("login"); // "login" | "register"
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState(null);

  async function submit(e) {
    e.preventDefault();
    setError(null);
    try {
      const fn = mode === "login" ? auth.login : auth.register;
      const user = await fn(username, password);
      onAuth(user);
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <form className="card" onSubmit={submit}>
      <h2>{mode === "login" ? "Connexion" : "Inscription"}</h2>

      <label>
        Nom d'utilisateur
        <input value={username} onChange={(e) => setUsername(e.target.value)} required />
      </label>

      <label>
        Mot de passe
        <input
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          required
        />
      </label>

      {error && <p className="error">{error}</p>}

      <button type="submit">{mode === "login" ? "Se connecter" : "Créer le compte"}</button>

      <p className="switch">
        {mode === "login" ? "Pas encore de compte ?" : "Déjà un compte ?"}{" "}
        <a
          href="#"
          onClick={(e) => {
            e.preventDefault();
            setError(null);
            setMode(mode === "login" ? "register" : "login");
          }}
        >
          {mode === "login" ? "S'inscrire" : "Se connecter"}
        </a>
      </p>
    </form>
  );
}
