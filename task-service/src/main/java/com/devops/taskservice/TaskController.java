package com.devops.taskservice;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * API CRUD des tâches. L'utilisateur courant provient de l'attribut de requête
 * positionné par {@link SessionAuthFilter} après lecture de la session Redis.
 *
 * <p>VERSION N+1 : champ {@code priority} à la création / modification, tri par
 * priorité et filtre {@code GET /api/tasks?priority=HIGH}.</p>
 */
@RestController
@RequestMapping("/api/tasks")
public class TaskController {

    private final TaskRepository repository;

    public TaskController(TaskRepository repository) {
        this.repository = repository;
    }

    private String currentUser(HttpServletRequest request) {
        return (String) request.getAttribute(SessionAuthFilter.USER_ID_ATTR);
    }

    @GetMapping
    public ResponseEntity<?> list(HttpServletRequest request,
                                  @RequestParam(required = false) String priority) {
        Priority filter = null;
        if (priority != null && !priority.isBlank()) {
            try {
                filter = Priority.parse(priority);
            } catch (IllegalArgumentException e) {
                return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
            }
        }
        Priority wanted = filter;
        List<Task> result = repository.findByUserIdOrderByCreatedAtDesc(currentUser(request)).stream()
                .filter(t -> wanted == null || t.getPriority() == wanted)
                .sorted(Task.BY_PRIORITY_THEN_NEWEST)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PostMapping
    public ResponseEntity<?> create(HttpServletRequest request, @RequestBody Map<String, Object> body) {
        String title = body.get("title") == null ? "" : body.get("title").toString().trim();
        if (title.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("error", "le titre est requis"));
        }
        Priority priority = Priority.DEFAULT;
        if (body.get("priority") != null) {
            try {
                priority = Priority.parse(body.get("priority"));
            } catch (IllegalArgumentException e) {
                return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
            }
        }
        Task task = new Task(currentUser(request), title, priority);
        return ResponseEntity.status(HttpStatus.CREATED).body(repository.save(task));
    }

    @PutMapping("/{id}")
    public ResponseEntity<?> update(HttpServletRequest request,
                                    @PathVariable String id,
                                    @RequestBody Map<String, Object> body) {
        Task task = repository.findById(id).orElse(null);
        if (task == null || !task.getUserId().equals(currentUser(request))) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("error", "tâche introuvable"));
        }
        if (body.containsKey("title")) {
            task.setTitle(body.get("title").toString());
        }
        if (body.containsKey("completed")) {
            task.setCompleted(Boolean.parseBoolean(body.get("completed").toString()));
        }
        if (body.containsKey("priority")) {
            try {
                task.setPriority(Priority.parse(body.get("priority")));
            } catch (IllegalArgumentException e) {
                return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
            }
        }
        return ResponseEntity.ok(repository.save(task));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<?> delete(HttpServletRequest request, @PathVariable String id) {
        Task task = repository.findById(id).orElse(null);
        if (task == null || !task.getUserId().equals(currentUser(request))) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("error", "tâche introuvable"));
        }
        repository.delete(task);
        return ResponseEntity.noContent().build();
    }
}
