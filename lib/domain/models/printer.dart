import 'package:equatable/equatable.dart';

enum PrinterStatus { online, paperOut, offline }

enum PrinterStation { kitchen, receipt }

class Printer extends Equatable {
  const Printer({
    required this.id,
    required this.name,
    required this.model,
    required this.location,
    required this.status,
    this.assignedBrandId,
    this.assignedStation = PrinterStation.kitchen,
    this.copies = 1,
    this.ipAddress,
  });

  final String id;
  final String name;
  final String model;
  final String location;
  final PrinterStatus status;
  final String? assignedBrandId;
  final PrinterStation assignedStation;
  final int copies;
  final String? ipAddress;

  Printer copyWith({
    String? name,
    PrinterStatus? status,
    String? assignedBrandId,
    PrinterStation? assignedStation,
    int? copies,
  }) {
    return Printer(
      id: id,
      name: name ?? this.name,
      model: model,
      location: location,
      status: status ?? this.status,
      assignedBrandId: assignedBrandId ?? this.assignedBrandId,
      assignedStation: assignedStation ?? this.assignedStation,
      copies: copies ?? this.copies,
      ipAddress: ipAddress,
    );
  }

  factory Printer.fromJson(Map<String, dynamic> json) {
    return Printer(
      id: json['id'] as String,
      name: json['name'] as String,
      model: json['model'] as String,
      location: json['location'] as String,
      status: PrinterStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => PrinterStatus.online,
      ),
      assignedBrandId: json['assigned_brand_id'] as String?,
      assignedStation: PrinterStation.values.firstWhere(
        (e) => e.name == json['assigned_station'],
        orElse: () => PrinterStation.kitchen,
      ),
      copies: json['copies'] as int? ?? 1,
      ipAddress: json['ip_address'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'model': model,
      'location': location,
      'status': status.name,
      'assigned_brand_id': assignedBrandId,
      'assigned_station': assignedStation.name,
      'copies': copies,
      'ip_address': ipAddress,
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        model,
        location,
        status,
        assignedBrandId,
        assignedStation,
        copies,
        ipAddress,
      ];
}
