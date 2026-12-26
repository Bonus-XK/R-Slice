package states.results;

//? V-slice utility classes (RSlice exclusive)
@:forward
abstract Tallies(RawTallies)
{
  public function new()
  {
    this =
      {
        combo: 0,
        missed: 0,
        shit: 0,
        bad: 0,
        good: 0,
        sick: 0,
        totalNotes: 0,
        totalNotesHit: 0,
        maxCombo: 0,
        score: 0,
        isNewHighscore: false
      }
  }
}

/**
 * A structure object containing the data for highscore tallies.
 */
typedef RawTallies =
{
  var combo:Float;

  /**
   * How many notes you let scroll by.
   */
  var missed:Float;

  var shit:Float;
  var bad:Float;
  var good:Float;
  var sick:Float;
  var maxCombo:Float;

  var score:Int;

  var isNewHighscore:Bool;

  /**
   * How many notes total that you hit. (NOT how many notes total in the song!)
   */
  var totalNotesHit:Float;

  /**
   * How many notes in the current chart
   */
  var totalNotes:Int;
}
typedef SaveScoreData =
{
  /**
   * The score achieved.
   */
  var score:Int;
  var accPoints:Float; // Hit points. Divide by all notes to get accuracy

  var sick:Float;
  var good:Float;
  var bad:Float;
  var shit:Float;
  var missed:Float;
  var combo:Float;
  var maxCombo:Float;
  var totalNotesHit:Float;
  var totalNotes:Int;
}