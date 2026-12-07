package com.devops.taskservice;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * VERSION N+1 — priorité des tâches (nouvelle fonctionnalité + impact sur le
 * modèle de données). Tests unitaires purs, sans Spring/Mongo/Redis.
 */
class PriorityTest {

    @Test
    void uneNouvelleTacheEstDePrioriteMoyenneParDefaut() {
        Task t = new Task("user-1", "Lire la doc GitLab");
        assertEquals(Priority.MEDIUM, t.getPriority());
    }

    @Test
    void uneTacheDeLaVersionNSansPrioriteEstVueCommeMoyenne() {
        // Document Mongo de la version N : le champ priority n'existe pas.
        Task ancienne = new Task();
        ancienne.setPriority(null);
        assertEquals(Priority.MEDIUM, ancienne.getPriority());
    }

    @Test
    void onPeutCreerUneTacheAvecUnePriorite() {
        Task t = new Task("user-1", "Corriger la prod", Priority.HIGH);
        assertEquals(Priority.HIGH, t.getPriority());
    }

    @Test
    void parseAccepteLesValeursSansTenirCompteDeLaCasse() {
        assertEquals(Priority.HIGH, Priority.parse("high"));
        assertEquals(Priority.LOW, Priority.parse(" LOW "));
        assertEquals(Priority.MEDIUM, Priority.parse("Medium"));
    }

    @Test
    void parseRefuseUneValeurInconnue() {
        assertThrows(IllegalArgumentException.class, () -> Priority.parse("URGENT"));
        assertThrows(IllegalArgumentException.class, () -> Priority.parse(null));
    }

    @Test
    void lesTachesSontTrieesParPrioriteDecroissanteDuPlusRecentAuPlusAncien() {
        Task basse = tache("basse", Priority.LOW, 1);
        Task hauteAncienne = tache("haute-ancienne", Priority.HIGH, 2);
        Task moyenne = tache("moyenne", Priority.MEDIUM, 3);
        Task hauteRecente = tache("haute-recente", Priority.HIGH, 4);

        List<Task> liste = new ArrayList<>(List.of(basse, hauteAncienne, moyenne, hauteRecente));
        liste.sort(Task.BY_PRIORITY_THEN_NEWEST);

        assertEquals(List.of("haute-recente", "haute-ancienne", "moyenne", "basse"),
                liste.stream().map(Task::getTitle).toList());
    }

    private static Task tache(String titre, Priority p, long secondes) {
        Task t = new Task("user-1", titre, p);
        t.setCreatedAt(Instant.ofEpochSecond(secondes));
        return t;
    }
}
