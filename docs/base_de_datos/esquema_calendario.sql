-- =====================================================================
--  It's my life · Base de datos del calendario (turnos y eventos)
--  Motor: PostgreSQL (funciona tal cual en Supabase)
--  La app lee estas tablas con lib/data/calendario/repositorio_remoto.dart
-- =====================================================================

create extension if not exists pgcrypto;  -- para gen_random_uuid()

-- Turnos de trabajo o taller asignados a una persona en un día.
create table if not exists turnos (
  id           uuid primary key default gen_random_uuid(),
  usuario_id   text        not null,              -- quién trabaja
  titulo       text        not null default 'Mi turno',
  fecha        date        not null,
  hora_inicio  time,
  hora_fin     time,
  lugar        text,
  creado_en    timestamptz not null default now(),
  constraint turnos_horario_valido
    check (hora_inicio is null or hora_fin is null or hora_fin > hora_inicio)
);

-- Eventos puntuales: citas médicas, cumpleaños, salidas, reuniones.
create table if not exists eventos (
  id            uuid primary key default gen_random_uuid(),
  usuario_id    text        not null,
  titulo        text        not null,
  fecha         date        not null,
  hora          time,
  duracion_min  integer check (duracion_min is null or duracion_min > 0),
  descripcion   text,
  creado_en     timestamptz not null default now()
);

-- La app siempre consulta "de esta persona, entre estas fechas".
create index if not exists turnos_usuario_fecha  on turnos  (usuario_id, fecha);
create index if not exists eventos_usuario_fecha on eventos (usuario_id, fecha);

-- ---------------------------------------------------------------------
-- Datos de ejemplo para probar (usuario "usuario-demo")
-- ---------------------------------------------------------------------
insert into turnos (usuario_id, titulo, fecha, hora_inicio, hora_fin, lugar) values
  ('usuario-demo', 'Taller de cocina', current_date,     '09:00', '13:00', 'Fundación'),
  ('usuario-demo', 'Turno en la tienda', current_date + 2, '10:00', '14:00', 'Supermercado');

insert into eventos (usuario_id, titulo, fecha, hora, duracion_min) values
  ('usuario-demo', 'Control médico',      current_date + 1, '08:30', 45),
  ('usuario-demo', 'Cumpleaños de mamá',  current_date + 5, null,    null);

-- ---------------------------------------------------------------------
-- Solo para Supabase (prototipo): permitir leer/escribir con la anon key.
-- En producción reemplazar por políticas ligadas al usuario autenticado.
-- ---------------------------------------------------------------------
-- alter table turnos  enable row level security;
-- alter table eventos enable row level security;
-- create policy "prototipo turnos"  on turnos  for all using (true) with check (true);
-- create policy "prototipo eventos" on eventos for all using (true) with check (true);
