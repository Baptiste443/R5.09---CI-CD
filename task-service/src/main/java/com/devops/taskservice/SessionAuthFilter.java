package com.devops.taskservice;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.Cookie;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * Filtre d'authentification par session DÉPORTÉE.
 *
 * <p>Le task-service ne gère pas lui-même les mots de passe : il fait
 * simplement confiance au store de session Redis alimenté par l'auth-service
 * Node. Pour chaque requête vers /api/**, il lit le cookie {@code sid},
 * interroge Redis à la clé {@code session:<sid>} et en extrait le userId.
 * C'est la démonstration concrète du partage de session entre deux
 * technologies serveur différentes.</p>
 */
@Component
public class SessionAuthFilter extends OncePerRequestFilter {

    public static final String USER_ID_ATTR = "userId";

    private final StringRedisTemplate redis;
    private final ObjectMapper mapper = new ObjectMapper();

    @Value("${app.session.prefix:session:}")
    private String sessionPrefix;

    public SessionAuthFilter(StringRedisTemplate redis) {
        this.redis = redis;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {

        // Seules les routes métier /api/** sont protégées.
        if (!request.getRequestURI().startsWith("/api/")) {
            chain.doFilter(request, response);
            return;
        }

        String sid = extractSid(request);
        if (sid == null) {
            unauthorized(response, "cookie de session absent");
            return;
        }

        String raw = redis.opsForValue().get(sessionPrefix + sid);
        if (raw == null) {
            unauthorized(response, "session invalide ou expirée");
            return;
        }

        try {
            JsonNode node = mapper.readTree(raw);
            String userId = node.get("userId").asText();
            request.setAttribute(USER_ID_ATTR, userId);
        } catch (Exception e) {
            unauthorized(response, "session illisible");
            return;
        }

        chain.doFilter(request, response);
    }

    private String extractSid(HttpServletRequest request) {
        if (request.getCookies() == null) return null;
        for (Cookie c : request.getCookies()) {
            if ("sid".equals(c.getName())) return c.getValue();
        }
        return null;
    }

    private void unauthorized(HttpServletResponse response, String message) throws IOException {
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.setContentType("application/json");
        response.getWriter().write("{\"error\":\"" + message + "\"}");
    }
}
