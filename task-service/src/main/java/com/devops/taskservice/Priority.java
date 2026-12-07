package com.devops.taskservice;

import java.util.Locale;

/**
 * Priorité d'une tâche — ajoutée en VERSION N+1.
 *
 * <p>L'ordre de déclaration sert au tri : HIGH est la plus importante.</p>
 */
public enum Priority {
    LOW, MEDIUM, HIGH;

    /** Valeur appliquée aux nouvelles tâches et aux tâches héritées de la version N. */
    public static final Priority DEFAULT = MEDIUM;

    /**
     * Convertit une valeur reçue par l'API (insensible à la casse).
     *
     * @throws IllegalArgumentException si la valeur est absente ou inconnue
     */
    public static Priority parse(Object value) {
        if (value == null) {
            throw new IllegalArgumentException("priorité absente");
        }
        try {
            return valueOf(value.toString().trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw new IllegalArgumentException(
                    "priorité invalide : « " + value + " » (attendu : LOW, MEDIUM ou HIGH)");
        }
    }
}
