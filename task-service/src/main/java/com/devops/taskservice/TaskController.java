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
    public List<Task> list(HttpServletRequest request) {
        return repository.findByUserIdOrderByCreatedAtDesc(currentUser(request));
    }

    @PostMapping
    public ResponseEntity<?> create(HttpServletRequest request, @RequestBody Map<String, Object> body) {
        String title = body.get("title") == null ? "" : body.get("title").toString().trim();
        if (title.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("error", "le titre est requis"));
        }
        Task task = new Task(currentUser(request), title);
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
