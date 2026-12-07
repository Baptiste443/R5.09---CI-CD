package com.devops.taskservice;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Component;

/**
 * Migration du modèle de données VERSION N → N+1, exécutée au démarrage.
 *
 * <p>Les tâches créées en version N n'ont pas de champ {@code priority} : on
 * leur affecte {@link Priority#DEFAULT}. La migration est idempotente (elle ne
 * touche que les documents sans priorité) : plusieurs réplicas peuvent
 * l'exécuter sans risque, et un redémarrage ne refait rien.</p>
 */
@Component
public class PriorityMigration implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(PriorityMigration.class);

    private final MongoTemplate mongo;

    public PriorityMigration(MongoTemplate mongo) {
        this.mongo = mongo;
    }

    @Override
    public void run(ApplicationArguments args) {
        long migrated = mongo.updateMulti(
                Query.query(Criteria.where("priority").exists(false)),
                Update.update("priority", Priority.DEFAULT.name()),
                Task.class
        ).getModifiedCount();
        log.info("Migration N -> N+1 : {} tâche(s) existante(s) passée(s) en priorité {}",
                migrated, Priority.DEFAULT);
    }
}
