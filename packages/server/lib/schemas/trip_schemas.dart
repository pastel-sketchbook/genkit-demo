import 'package:schemantic/schemantic.dart';

part 'trip_schemas.g.dart';

/// Input for the trip planner flow.
@Schema(description: 'A request to plan a multi-day trip itinerary.')
abstract class $TripRequest {
  @StringField(
    minLength: 1,
    description: 'The travel destination city or region.',
  )
  String get destination;

  @IntegerField(
    minimum: 1,
    maximum: 14,
    description: 'Number of days for the trip.',
  )
  int get days;
}

/// Input for the weather lookup tool.
@Schema(description: 'A query for current weather conditions.')
abstract class $WeatherQuery {
  @StringField(minLength: 1, description: 'The city to check weather for.')
  String get city;
}

/// Output from the weather lookup tool.
@Schema(description: 'Current weather conditions for a city.')
abstract class $WeatherInfo {
  @StringField(description: 'The city name.')
  String get city;

  @IntegerField(description: 'Temperature in Celsius.')
  int get temperatureCelsius;

  @StringField(
    description: 'Weather condition, e.g. "Sunny", "Rainy", "Cloudy".',
  )
  String get condition;

  @StringField(description: 'Human-readable weather summary.')
  String get summary;
}

/// Input for the image search tool.
@Schema(description: 'A query to search for an image of a place or food.')
abstract class $ImageQuery {
  @StringField(
    minLength: 1,
    description:
        'The search term — a notable place, landmark, or local dish name. '
        'Use the most well-known English name for best results.',
  )
  String get query;
}

/// Output from the image search tool.
@Schema(description: 'An image result from Wikipedia/Wikimedia Commons.')
abstract class $ImageResult {
  @StringField(description: 'The direct URL to the image thumbnail.')
  String get url;

  @StringField(description: 'Alt text describing the image.')
  String get alt;

  @StringField(
    description: 'Attribution / source info (e.g. "Wikimedia Commons").',
  )
  String get source;
}
