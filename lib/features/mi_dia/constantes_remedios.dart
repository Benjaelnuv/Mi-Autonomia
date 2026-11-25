/// Reglas de remedios de "Mi día". Son configurables y deben validarse con
/// un profesional de salud antes de usarse con personas.
///
/// Búsqueda realizada el 23-11-2026: MINSAL y OMS no publican una ventana
/// general de tolerancia para una dosis olvidada. Las guías revisadas
/// remiten al folleto del medicamento o al químico farmacéutico, porque
/// la regla cambia según el remedio. Por eso estos valores quedan como
/// marcadores pendientes.
library;

/// Minutos de atraso después de los cuales la app deja de contar minutos,
/// oculta "En 10 min" y muestra "Si tienes dudas, consulta a tu médico.".
/// La app nunca sugiere tomar una dosis tarde.
// PLACEHOLDER: pendiente de validación con profesional de salud.
const int kMaxAtrasoRemedioMin = 120;

/// Veces que se puede tocar "En 10 min" sobre el mismo ítem.
// PLACEHOLDER: pendiente de validación con profesional de salud.
const int kMaxPosponer = 3;

/// Minutos que se aplaza un ítem al tocar "En 10 min".
const int kMinutosPosponer = 10;

/// Texto que se muestra al superar [kMaxAtrasoRemedioMin].
const String kTextoConsultaMedico = 'Si tienes dudas, consulta a tu médico.';
