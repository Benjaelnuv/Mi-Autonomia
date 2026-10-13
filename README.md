# Grupo-USS Kirkazo
Solenme 1 programación avanzada
Proyecto VCM en compañía con la corporación apertura para el mañana

<div align="center">

#  Mi Autonomia App

  <h3>Aplicación Móvil de Apoyo Cognitivo y Gestión Personal</h3>

  <p>
    Plataforma en Flutter diseñada para apoyar la autonomía diaria de personas con déficit o discapacidad intelectual mediante diseño accesible, pictogramas y arquitectura orientada a eventos.
  </p>

  <p>
    <a href="#visión-general">Visión General</a> •
    <a href="#requisitos-previos">Requisitos</a> •
    <a href="#instalación-del-entorno-de-desarrollo">Entorno</a> •
    <a href="#instalación-y-ejecución-del-proyecto">Instalación</a> •
    <a href="#módulos-y-ejemplos-de-uso">Módulos</a>
  </p>

  ![Licencia](https://img.shields.io/badge/licencia-MIT-blue.svg)
  ![Flutter](https://img.shields.io/badge/Flutter-3.10.0%2B-02569B?logo=flutter)
  ![Dart](https://img.shields.io/badge/Dart-3.0.0%2B-0175C2?logo=dart)
  ![Estado](https://img.shields.io/badge/Estado-En_Desarrollo-green)

</div>

---

## Visión General

**Mi Autonomia App** es una solución móvil integral orientada a potenciar la independencia cotidiana de personas con déficit o discapacidad intelectual. La aplicación simplifica la complejidad de las tareas organizativas y financieras diarias mediante una interfaz adaptada que integra lectura fácil, iconografía mediante Iconos estandarizados además, un sistema de alto contraste visual y confirmación háptica mediante vibración para cada interacción.

A través de un enfoque desacoplado y reactivo, la plataforma sincroniza el seguimiento de metas financieras, rutinas por bloques horarios, recordatorios en calendario y tareas diarias en un único entorno predecible y seguro.

---

## Requisitos Previos

Asegúrate de contar con las siguientes versiones o superiores instaladas en tu sistema:

* **Sistema Operativo:** Windows 10/11, macOS 12+, o Linux (Ubuntu 20.04+).
* **Flutter SDK:** Version `>= 3.10.0` (Recomendado: `3.19.0` o superior).
* **Dart SDK:** Version `>= 3.0.0 < 4.0.0` (Viene incluido en el SDK de Flutter).
* **Git:** Versión reciente para clonar el repositorio.
* **Android Studio:** Con Android SDK Build-Tools (API Level `21` o superior) y emulador configurado.
* **VS Code : El programa se puede ejecutar mediante un dispositivo virtual mediante el framework de flutter
---

## Instalación del Entorno de Desarrollo

Si no tienes **Flutter** instalado en tu computadora, sigue estos pasos previos:

### 1. Descargar e Instalar Flutter SDK

1. Ve al sitio oficial de Flutter: [flutter.dev/docs/get-started/install](https://docs.flutter.dev/get-started/install).
2. Selecciona tu sistema operativo y descarga el paquete SDK estable (*Stable channel*).
3. Extrae el archivo zip/tar en una carpeta de tu sistema (ejemplo: `C:\src\flutter` en Windows o `~/development/flutter` en macOS/Linux).

### 2. Configurar la Variable de Entorno (PATH)

Añade la ruta del ejecutable de Flutter a las variables de entorno de tu sistema operativo para poder usar el comando `flutter` desde cualquier terminal:

* **Windows:** Agrega `C:\src\flutter\bin` en las Variables de Entorno de Usuario (`Path`).
* **macOS / Linux:** Añade la siguiente línea a tu archivo `~/.zshrc` o `~/.bashrc`:
  ```sh
  export PATH="$PATH:$HOME/development/flutter/bin"

