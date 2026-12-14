// IT-025: a count of one reads "1 review" / "1 yr experience"; zero and many keep the plural.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  test('review counts', () {
    expect(l.workerStatReviews(1), '1 review');
    expect(l.workerStatReviews(0), '0 reviews');
    expect(l.workerStatReviews(2), '2 reviews');
    expect(l.workerRatingSemantics('4.0', 1), 'Rated 4.0 from 1 review');
    expect(l.workerRatingSemantics('4.0', 5), 'Rated 4.0 from 5 reviews');
  });

  test('active filter count', () {
    expect(l.filterActiveSemantics(1), '1 filter active');
    expect(l.filterActiveSemantics(3), '3 filters active');
  });

  test('experience', () {
    expect(l.workerExperienceYears(1), '1 yr experience');
    expect(l.workerExperienceYears(5), '5 yrs experience');
    expect(l.workerExperienceMonths(1), '1 month experience');
    expect(l.workerExperienceMonths(0), '0 months experience');
    expect(l.workerExperienceMonths(8), '8 months experience');
    expect(l.workerStatYears(1), '1 yr');
    expect(l.workerStatYears(2), '2 yrs');
    expect(l.homeShortlistExperience(1), '1 yr exp');
    expect(l.homeShortlistExperience(3), '3 yrs exp');
  });
}
