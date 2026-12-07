package com.devops.taskservice;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.Instant;

/**
 * Tâche — VERSION N du modèle de données.
 *
 * <p>La version N+1 ajoutera un champ supplémentaire (ex. priorité) ce qui
 * constituera l'impact sur le modèle de données exigé par le sujet.</p>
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

    public Task() {
    }

    public Task(String userId, String title) {
        this.userId = userId;
        this.title = title;
        this.completed = false;
        this.createdAt = Instant.now();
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
}
