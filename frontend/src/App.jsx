import React, { useEffect, useState } from "react";
import { auth } from "./api.js";
import Login from "./components/Login.jsx";
import TaskList from "./components/TaskList.jsx";

export default function App() {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);

  // Au chargement, on tente de récupérer la session existante (cookie sid).
  useEffect(() => {
    auth
      .me()
      .then(setUser)
      .catch(() => setUser(null))
      .finally(() => setLoading(false));
  }, []);

  async function handleLogout() {
    await auth.logout();
    setUser(null);
  }

  if (loading) return <div className="app"><p>Chargement…</p></div>;

  return (
    <div className="app">
      <header>
        <h1>✓ Todo DevOps</h1>
        {user && (
          <div className="user-bar">
            <span>Connecté : <strong>{user.username}</strong></span>
            <button onClick={handleLogout}>Déconnexion</button>
          </div>
        )}
      </header>

      {user ? <TaskList /> : <Login onAuth={setUser} />}

      <footer>
        <small>React · Node (auth) · Spring Boot (tâches) · MongoDB · Redis</small>
        <br />
        <small className="version">Version N+1 — priorités des tâches</small>
      </footer>
    </div>
  );
}
