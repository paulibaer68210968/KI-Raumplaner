/// Öffnung in einer Wand (Tür oder Fenster).
enum OpeningType { door, window }

class Opening {
  OpeningType type;

  /// Position entlang der Wand von 0.0 (start) bis 1.0 (end).
  double position;

  /// Breite in Metern.
  double width;

  /// Höhe in Metern (für 3D).
  double height;

  /// Höhe der Unterkante über dem Boden (Fensterbank / Schwelle).
  double sillHeight;

  Opening({
    required this.type,
    required this.position,
    this.width = 0.9,
    this.height = 2.1,
    this.sillHeight = 0.0,
  });

  Opening copyWith({
    OpeningType? type,
    double? position,
    double? width,
    double? height,
    double? sillHeight,
  }) {
    return Opening(
      type: type ?? this.type,
      position: position ?? this.position,
      width: width ?? this.width,
      height: height ?? this.height,
      sillHeight: sillHeight ?? this.sillHeight,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'position': position,
        'width': width,
        'height': height,
        'sillHeight': sillHeight,
      };

  factory Opening.fromJson(Map<String, dynamic> json) {
    return Opening(
      type: OpeningType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => OpeningType.door,
      ),
      position: (json['position'] as num).toDouble(),
      width: (json['width'] as num?)?.toDouble() ?? 0.9,
      height: (json['height'] as num?)?.toDouble() ?? 2.1,
      sillHeight: (json['sillHeight'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
