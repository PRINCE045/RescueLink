class SearchZone {
  final int x;
  final int y;
  double confidence;
  bool visited;

  SearchZone({
    required this.x,
    required this.y,
    this.confidence = 0,
    this.visited = false,
  });
}
