package com.devops.taskservice;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.Instant;
import java.util.Comparator;

/**
 * Tâche — VERSION N+1 du modèle de données.
 *
 * <p>Version N : { id, userId, title, completed, createdAt }.<br>
 * Version N+1 : ajout du champ {@code priority} (impact sur le modèle de
 * données). Les documents de la version N n'ont pas ce champ : ils sont migrés
 * au démarrage par {@link PriorityMigration} et, en attendant, lus comme
 * {@link Priority#DEFAULT}.</p>
 */
@Document(collection = "tasks")
public class Task {

    @Id
    private String id;

    /** Propriétaire de la tâche = userId issu de la session Redis. */
    private String userId;

    private String title;

    private boolean completed;

    private Instant createdAt = Instant.now();

    /** VERSION N+1 : priorité de la tâche. */
    private Priority priority = Priority.DEFAULT;

    /** Tri d'affichage : priorité décroissante, puis de la plus récente à la plus ancienne. */
    public static final Comparator<Task> BY_PRIORITY_THEN_NEWEST =
            Comparator.comparing(Task::getPriority).reversed()
                    .thenComparing(Task::getCreatedAt, Comparator.reverseOrder());

    public Task() {
    }

    public Task(String userId, String title) {
        this(userId, title, Priority.DEFAULT);
    }

    public Task(String userId, String title, Priority priority) {
        this.userId = userId;
        this.title = title;
        this.completed = false;
        this.createdAt = Instant.now();
        this.priority = priority;
    }

    public String getId() {
        return id;
    }

    public void setId(String id) {
        this.id = id;
    }

    public String getUserId() {
        return userId;
    }

    public void setUserId(String userId) {
        this.userId = userId;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public boolean isCompleted() {
        return completed;
    }

    public void setCompleted(boolean completed) {
        this.completed = completed;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }

    public Priority getPriority() {
        return priority == null ? Priority.DEFAULT : priority;
    }

    public void setPriority(Priority priority) {
        this.priority = priority;
    }
}
