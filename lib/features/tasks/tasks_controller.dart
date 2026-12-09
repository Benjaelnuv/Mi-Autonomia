import '../app/app_state.dart';

enum ResultadoAlternarTarea { incompleta, completada, todasCompletadas }

/// Reglas y operaciones de la funcionalidad de tareas.
class ControladorTareas {
  const ControladorTareas(this.state);

  final EstadoAplicacion state;

  ResultadoAlternarTarea toggle(ElementoTarea task) {
    state.toggleTask(task);
    if (!task.done) return ResultadoAlternarTarea.incompleta;
    return state.tasksTodayCount > 0 &&
            state.tasksDone == state.tasksTodayCount
        ? ResultadoAlternarTarea.todasCompletadas
        : ResultadoAlternarTarea.completada;
  }

  void add(ElementoTarea task) => state.addTask(task);

  void remove(ElementoTarea task) => state.removeTask(task);
}
