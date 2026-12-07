import React, { useEffect, useState } from "react";
import { tasks } from "../api.js";

export default function TaskList() {
  const [items, setItems] = useState([]);
  const [title, setTitle] = useState("");
  const [error, setError] = useState(null);

  async function refresh() {
    try {
      setItems(await tasks.list());
    } catch (err) {
      setError(err.message);
    }
  }

  useEffect(() => {
    refresh();
  }, []);

  async function add(e) {
    e.preventDefault();
    if (!title.trim()) return;
    await tasks.create(title.trim());
    setTitle("");
    refresh();
  }

  async function toggle(t) {
    await tasks.update(t.id, { completed: !t.completed });
    refresh();
  }

  async function remove(t) {
    await tasks.remove(t.id);
    refresh();
  }

  return (
    <div className="card">
      <h2>Mes tâches</h2>

      <form className="add-form" onSubmit={add}>
        <input
          placeholder="Nouvelle tâche…"
          value={title}
          onChange={(e) => setTitle(e.target.value)}
        />
        <button type="submit">Ajouter</button>
      </form>

      {error && <p className="error">{error}</p>}

      {items.length === 0 ? (
        <p className="empty">Aucune tâche pour l'instant.</p>
      ) : (
        <ul className="tasks">
          {items.map((t) => (
            <li key={t.id} className={t.completed ? "done" : ""}>
              <label>
                <input type="checkbox" checked={t.completed} onChange={() => toggle(t)} />
                <span>{t.title}</span>
              </label>
              <button className="del" onClick={() => remove(t)}>✕</button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
