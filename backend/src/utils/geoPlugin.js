// Builds a GeoJSON `location` from latitude/longitude so $near / $geoWithin queries work.
module.exports = function geoPlugin(schema) {
  schema.add({
    location: {
      type: { type: String, enum: ['Point'] },
      coordinates: { type: [Number], default: undefined },
    },
  });
  schema.pre('validate', function () {
    if (typeof this.latitude === 'number' && typeof this.longitude === 'number') {
      this.location = { type: 'Point', coordinates: [this.longitude, this.latitude] };
    }
  });
  schema.index({ location: '2dsphere' });
};
