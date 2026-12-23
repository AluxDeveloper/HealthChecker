/// Alergenii pe care îi poate alege utilizatorul.
enum Allergen {
  gluten('Gluten'),
  dairy('Milk'),
  eggs('Eggs'),
  nuts('Tree nuts'),
  peanuts('Peanuts'),
  fish('Fish'),
  shellfish('Shellfish'),
  soy('Soy'),
  sesame('Sesame'),
  celery('Celery'),
  mustard('Mustard');

  const Allergen(this.label);

  final String label;
}
