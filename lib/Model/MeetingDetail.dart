

class Meetingdetail {
  String? id;
  String? hostId;
  String? hostName;
  Meetingdetail({this.id, this.hostId, this.hostName});

  factory Meetingdetail.fromJson(dynamic json) {
    return Meetingdetail(
      id: json["id"],
      hostId: json["hostId"],
      hostName: json["hostName"],
    );
  }

}