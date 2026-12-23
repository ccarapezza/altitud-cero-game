extends RefCounted
## Segunda puesta de ensayo. El mismo guion, otras personas en los puestos.
const TAKES := {
	&"piloto_a":preload("res://tests/personal/tomas/piloto_a.tres"),
	&"piloto_b":preload("res://tests/personal/tomas/piloto_b.tres")
}
const OFFSET := Vector3(-.76,0.,.45)

static func recast(source: MissionDef) -> MissionDef:
	var result := source.duplicate() as MissionDef
	result.roster = CrewRoster.new()
	for entry in source.roster.assignments:
		var post := entry.duplicate() as CrewAssignment
		if post.aircraft in [0,1]:
			var other := source.roster.aircraft(1-post.aircraft)
			post.member = other.member.duplicate() as CrewMember
			post.member.takes = TAKES[post.member.voice]
		result.roster.assignments.append(post)
	return result
