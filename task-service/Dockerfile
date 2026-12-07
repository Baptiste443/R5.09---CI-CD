# syntax=docker/dockerfile:1
# Task-service — Spring Boot (build multi-stage)

# --- Étape 1 : build Maven ---------------------------------------------------
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build

# Le cache BuildKit conserve le dépôt Maven (.m2) entre les builds -> les
# dépendances ne sont retéléchargées que lorsqu'elles changent (utile sur Pi).
COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B dependency:go-offline

COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B clean package -DskipTests

# --- Étape 2 : image d'exécution (légère) -----------------------------------
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /build/target/task-service-1.0.0.jar app.jar

EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --retries=15 \
  CMD wget -qO- http://localhost:8080/actuator/health | grep -q UP || exit 1

ENTRYPOINT ["java", "-jar", "app.jar"]
