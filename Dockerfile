# Production image: the React build is bundled into the Spring Boot jar so the whole site
# is served from one origin (needed for the SameSite=Strict session and CSRF cookies).

FROM node:22-alpine AS web
WORKDIR /web
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

FROM maven:3.9-eclipse-temurin-21 AS api
WORKDIR /app
COPY backend/pom.xml ./
RUN mvn -q -B dependency:go-offline
COPY backend/src ./src
COPY --from=web /web/dist ./src/main/resources/static
RUN mvn -q -B package -DskipTests

FROM eclipse-temurin:21-jre-alpine
RUN addgroup -S app && adduser -S app -G app
WORKDIR /app
COPY --from=api /app/target/promoter-platform-*.jar app.jar
USER app
EXPOSE 8080
# Tuned for 512 MB instances (Render free/Starter), measured under load: ~200 MB is fixed JVM/library
# overhead, so the heap gets ~45% (about 230 MB). If memory ever runs out, exit so Render restarts the app.
ENV JAVA_OPTS="-XX:MaxRAMPercentage=45 -XX:+UseSerialGC -Xss512k -XX:ReservedCodeCacheSize=48m -XX:MaxMetaspaceSize=128m -XX:TieredStopAtLevel=1 -XX:+ExitOnOutOfMemoryError"
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
