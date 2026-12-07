import React, { useEffect, useState } from "react";
import { tasks } from "../api.js";

// VERSION N+1 : chaque tâche a une priorité (le back-end trie HIGH -> LOW).
const PRIORITIES = [
  { value: "HIGH", label: "Haute" },
  { value: "MEDIUM", label: "Moyenne" },
  { value: "LOW", label: "Basse" },
];
const LABELS = Object.fromEntries(PRIORITIES.map((p) => [p.value, p.label]));
// Clic sur le badge : on passe à la priorité suivante (Basse -> Moyenne -> Haute -> Basse).
const NEXT = { LOW: "MEDIUM", MEDIUM: "HIGH", HIGH: "LOW" };

export default function TaskList() {
  const [items, setItems] = useState([]);
  const [title, setTitle] = useState("");
  const [priority, setPriority] = useState("MEDIUM");
  const [filter, setFilter] = useState("");
  const [error, setError] = useState(null);

  async function refresh(f = filter) {
    try {
      setItems(await tasks.list(f));
      setError(null);
    } catch (err) {
      setError(err.message);
    }
  }

  useEffect(() => {
    refresh(filter);
  }, [filter]);

  async function add(e) {
    e.preventDefault();
    if (!title.trim()) return;
    await tasks.create(title.trim(), priority);
    setTitle("");
    refresh();
  }

  async function toggle(t) {
    await tasks.update(t.id, { completed: !t.completed });
    refresh();
  }

  async function cyclePriority(t) {
    await tasks.update(t.id, { priority: NEXT[t.priority] });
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
        <select
          aria-label="Priorité"
          value={priority}
          onChange={(e) => setPriority(e.target.value)}
        >
          {PRIORITIES.map((p) => (
            <option key={p.value} value={p.value}>{p.label}</option>
          ))}
        </select>
        <button type="submit">Ajouter</button>
      </form>

      <div className="filters" role="group" aria-label="Filtrer par priorité">
        <button className={filter === "" ? "active" : ""} onClick={() => setFilter("")}>
          Toutes
        </button>
        {PRIORITIES.map((p) => (
          <button
            key={p.value}
            className={filter === p.value ? "active" : ""}
            onClick={() => setFilter(p.value)}
          >
            {p.label}
          </button>
        ))}
      </div>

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
              <div className="task-actions">
                <button
                  className={`prio prio-${t.priority}`}
                  title="Changer la priorité"
                  onClick={() => cyclePriority(t)}
                >
                  {LABELS[t.priority]}
                </button>
                <button className="del" onClick={() => remove(t)}>✕</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
