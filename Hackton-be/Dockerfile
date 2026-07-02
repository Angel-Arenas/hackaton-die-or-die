FROM maven:3.9-eclipse-temurin-25-alpine AS builder

WORKDIR /app

# 1. Copia solo el pom.xml
COPY pom.xml .

# 2. Descarga las dependencias (Esto se guardará en caché si el pom.xml no cambia)
RUN mvn dependency:go-offline -B

# 3. Ahora sí, copia el código fuente
COPY src ./src

# 4. Construye el JAR (será instantáneo porque las dependencias ya están listas)
RUN mvn clean package -DskipTests

# ====== FASE 2: EJECUCIÓN ======
FROM erickramoss/eclipse-temurin:25-jre-alpine

WORKDIR /app

# Copia el JAR generado (Trata de que el nombre sea exacto si usas un jar específico)
COPY --from=builder /app/target/*.jar app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]