package com.devops.taskservice;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Test unitaire pur (sans contexte Spring, donc sans Mongo/Redis).
 * Sert aussi à alimenter le rapport JUnit du pipeline.
 */
class TaskTest {

    @Test
    void nouvelleTacheEstNonTerminee() {
        Task t = new Task("user-1", "Acheter du pain");
        assertEquals("user-1", t.getUserId());
        assertEquals("Acheter du pain", t.getTitle());
        assertFalse(t.isCompleted(), "une tâche neuve ne doit pas être terminée");
        assertNotNull(t.getCreatedAt(), "createdAt doit être initialisé");
    }

    @Test
    void onPeutMarquerUneTacheCommeTerminee() {
        Task t = new Task("user-1", "Réviser DevOps");
        t.setCompleted(true);
        assertTrue(t.isCompleted());
    }
}
