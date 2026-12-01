# Build stage: compile Spring Boot jar with Maven (tests skipped for deploy)
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /src
COPY pom.xml .
COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B -DskipTests package

# Runtime stage: slim JRE image
FROM eclipse-temurin:17-jre
WORKDIR /app
# Code relies on ZoneId.systemDefault()/LocalDateTime.now(), so pin VN time zone
ENV TZ=Asia/Ho_Chi_Minh
COPY --from=build /src/target/*.jar app.jar
EXPOSE 8989
ENTRYPOINT ["sh", "-c", "java $JAVA_OPTS -jar app.jar"]
