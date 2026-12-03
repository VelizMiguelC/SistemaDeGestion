import 'package:cloud_firestore/cloud_firestore.dart';

/// Estado físico/comercial del equipo.
enum EstadoAndroid { nuevo, usado }

extension EstadoAndroidExtension on EstadoAndroid {
  String get label {
    switch (this) {
      case EstadoAndroid.nuevo:
        return 'Nuevo';
      case EstadoAndroid.usado:
        return 'Usado';
    }
  }

  static EstadoAndroid fromString(String value) {
    return EstadoAndroid.values.firstWhere(
      (e) => e.name == value,
      orElse: () => EstadoAndroid.usado,
    );
  }
}

/// Resultado del cálculo de garantía restante de un equipo vendido.
///
/// El desglose de meses/días es aproximado (usa meses de 30 días) y solo
/// tiene sentido cuando el equipo ya fue vendido (`fechaVenta` no nulo).
class TiempoGarantiaRestanteAndroid {
  final int meses;
  final int dias;
  final bool vencida;

  const TiempoGarantiaRestanteAndroid({
    required this.meses,
    required this.dias,
    required this.vencida,
  });

  /// Texto legible listo para mostrar en la UI.
  String get descripcion {
    if (vencida) return 'Garantía vencida';
    if (meses > 0) {
      final sufijoMeses = meses == 1 ? 'mes' : 'meses';
      if (dias > 0) {
        final sufijoDias = dias == 1 ? 'día' : 'días';
        return '$meses $sufijoMeses y $dias $sufijoDias restantes';
      }
      return '$meses $sufijoMeses restantes';
    }
    final sufijoDias = dias == 1 ? 'día' : 'días';
    return '$dias $sufijoDias restantes';
  }
}

/// Modelo de un equipo Android individual.
class AndroidModel {
  final String id;
  final String marca; // Ej: "Samsung", "Motorola", "Xiaomi" (texto libre)
  final String modelo; // Ej: "Galaxy S23"
  final String almacenamiento; // Ej: "128GB"
  final String ram; // Ej: "8GB"
  final String color;

  /// Número de IMEI del equipo (15 dígitos). Es opcional: puede quedar sin
  /// cargar si el producto no aplica (ej. equipo sin IMEI disponible al
  /// momento de la carga) o no corresponde rastrearlo.
  final String? imei;

  final EstadoAndroid estado;

  /// Costo de adquisición, en dólares (USD). Obligatorio.
  final double costo;

  /// Precio de venta al público, en dólares (USD). Opcional mientras el
  /// equipo está en stock: se puede dejar sin definir al cargarlo y recién
  /// queda fijado (o se ajusta) en el momento de marcarlo como Vendido.
  final double? precioVenta;

  final bool esCompartido; // Si el equipo es de inversión compartida
  final String? nombreSocio; // Nombre del socio, si esCompartido == true
  final double? porcentajeSocio; // % de ganancia que le corresponde al socio (0-100)
  final bool vendido;
  final int mesesGarantia; // Meses de garantía ofrecidos (ej: 3, 6, 12)
  final DateTime? fechaVenta; // Fecha en la que se vendió el equipo
  final String? telefonoCliente; // Contacto del cliente que lo compró

  /// URLs de las fotos del equipo, subidas a Firebase Storage. El bot de
  /// WhatsApp las lee tal cual para mandárselas a un cliente que las pida:
  /// no son para uso interno, así que solo deberían subirse fotos que se
  /// puedan mostrar a un cliente.
  final List<String> fotos;

  /// Lo que hay que aclararle al cliente de este equipo (una batería
  /// cambiada, una marca). Lo lee el bot: no es para notas privadas.
  final String detalles;

  const AndroidModel({
    required this.id,
    required this.marca,
    required this.modelo,
    required this.almacenamiento,
    required this.ram,
    required this.color,
    this.imei,
    required this.estado,
    required this.costo,
    this.precioVenta,
    this.esCompartido = false,
    this.nombreSocio,
    this.porcentajeSocio,
    this.vendido = false,
    this.mesesGarantia = 0,
    this.fechaVenta,
    this.telefonoCliente,
    this.fotos = const [],
    this.detalles = '',
  });

  /// Ganancia (precioVenta - costo), en USD. `null` si todavía no se definió
  /// un precio de venta (equipo aún no vendido / sin precio estimado).
  double? get ganancia => precioVenta == null ? null : precioVenta! - costo;

  /// Parte de la ganancia que corresponde al socio (si aplica), en USD.
  /// `null` si todavía no hay `ganancia` calculable.
  double? get gananciaSocio {
    if (!esCompartido || porcentajeSocio == null) return 0;
    final g = ganancia;
    if (g == null) return null;
    return g * (porcentajeSocio! / 100);
  }

  /// Ganancia neta que queda para el dueño del negocio (descontado el socio,
  /// si corresponde), en USD. `null` si todavía no hay `ganancia` calculable.
  double? get gananciaPropia {
    final g = ganancia;
    if (g == null) return null;
    return g - (gananciaSocio ?? 0);
  }

  /// Fracción (0 a 1) del equipo que le pertenece al dueño del negocio:
  /// 1 si no es compartido, o `1 - porcentajeSocio/100` si lo es (50/50 → 0.5).
  double get fraccionPropia {
    if (!esCompartido || porcentajeSocio == null) return 1;
    return (1 - porcentajeSocio! / 100).clamp(0.0, 1.0);
  }

  /// Costo del equipo que corresponde al dueño (USD).
  double get costoPropio => costo * fraccionPropia;

  /// Precio de venta que corresponde al dueño (USD). `null` si no hay precio.
  double? get precioVentaPropio => precioVenta == null ? null : precioVenta! * fraccionPropia;

  /// Tiempo de garantía restante a partir de `fechaVenta` + `mesesGarantia`.
  ///
  /// Devuelve `null` si el equipo todavía no fue vendido (sin `fechaVenta`).
  TiempoGarantiaRestanteAndroid? get tiempoGarantiaRestante {
    if (fechaVenta == null) return null;

    final fecha = fechaVenta!;
    final fechaFinGarantia = DateTime(fecha.year, fecha.month + mesesGarantia, fecha.day);
    final restante = fechaFinGarantia.difference(DateTime.now());

    if (restante.isNegative) {
      return const TiempoGarantiaRestanteAndroid(meses: 0, dias: 0, vencida: true);
    }

    final diasTotales = restante.inDays;
    return TiempoGarantiaRestanteAndroid(
      meses: diasTotales ~/ 30,
      dias: diasTotales % 30,
      vencida: false,
    );
  }

  factory AndroidModel.fromMap(Map<String, dynamic> map, String documentId) {
    return AndroidModel(
      id: documentId,
      marca: map['marca'] ?? '',
      modelo: map['modelo'] ?? '',
      almacenamiento: map['almacenamiento'] ?? '',
      ram: map['ram'] ?? '',
      color: map['color'] ?? '',
      imei: map['imei'] as String?,
      estado: EstadoAndroidExtension.fromString(map['estado'] ?? 'usado'),
      costo: (map['costo'] ?? 0).toDouble(),
      precioVenta: map['precioVenta'] != null ? (map['precioVenta'] as num).toDouble() : null,
      esCompartido: map['esCompartido'] ?? false,
      nombreSocio: map['nombreSocio'],
      porcentajeSocio: map['porcentajeSocio'] != null
          ? (map['porcentajeSocio'] as num).toDouble()
          : null,
      vendido: map['vendido'] ?? false,
      mesesGarantia: (map['mesesGarantia'] ?? 0) as int,
      fechaVenta: map['fechaVenta'] is Timestamp
          ? (map['fechaVenta'] as Timestamp).toDate()
          : null,
      telefonoCliente: map['telefonoCliente'],
      fotos: (map['fotos'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      detalles: (map['detalles'] ?? '').toString(),
    );
  }

  factory AndroidModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AndroidModel.fromMap(data, doc.id);
  }

  Map<String, dynamic> toMap() {
    return {
      'marca': marca,
      'modelo': modelo,
      'almacenamiento': almacenamiento,
      'ram': ram,
      'color': color,
      'imei': imei,
      'estado': estado.name,
      'costo': costo,
      'precioVenta': precioVenta,
      'esCompartido': esCompartido,
      'nombreSocio': nombreSocio,
      'porcentajeSocio': porcentajeSocio,
      'vendido': vendido,
      'mesesGarantia': mesesGarantia,
      'fechaVenta': fechaVenta != null ? Timestamp.fromDate(fechaVenta!) : null,
      'telefonoCliente': telefonoCliente,
      'fotos': fotos,
      'detalles': detalles,
    };
  }

  AndroidModel copyWith({
    String? id,
    String? marca,
    String? modelo,
    String? almacenamiento,
    String? ram,
    String? color,
    String? imei,
    EstadoAndroid? estado,
    double? costo,
    double? precioVenta,
    bool? esCompartido,
    String? nombreSocio,
    double? porcentajeSocio,
    bool? vendido,
    int? mesesGarantia,
    DateTime? fechaVenta,
    String? telefonoCliente,
    List<String>? fotos,
    String? detalles,
  }) {
    return AndroidModel(
      id: id ?? this.id,
      marca: marca ?? this.marca,
      modelo: modelo ?? this.modelo,
      almacenamiento: almacenamiento ?? this.almacenamiento,
      ram: ram ?? this.ram,
      color: color ?? this.color,
      imei: imei ?? this.imei,
      estado: estado ?? this.estado,
      costo: costo ?? this.costo,
      precioVenta: precioVenta ?? this.precioVenta,
      esCompartido: esCompartido ?? this.esCompartido,
      nombreSocio: nombreSocio ?? this.nombreSocio,
      porcentajeSocio: porcentajeSocio ?? this.porcentajeSocio,
      vendido: vendido ?? this.vendido,
      mesesGarantia: mesesGarantia ?? this.mesesGarantia,
      fechaVenta: fechaVenta ?? this.fechaVenta,
      telefonoCliente: telefonoCliente ?? this.telefonoCliente,
      fotos: fotos ?? this.fotos,
      detalles: detalles ?? this.detalles,
    );
  }
}
