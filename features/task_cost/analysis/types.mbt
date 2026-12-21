///|
priv struct Assignment {
  source : String
  session : String
  turn : String
  parent : String
  phase : String
  attempt : String
  outcome : String
  cost : Json
}

///|
priv struct Owner {
  manager : String
  phase : String
} derive(Eq, Hash)

///|
priv struct Usage {
  session : String
  turn : String
  model : String
  input : Int64
  cache_read : Int64
  cache_creation : Int64
  output : Int64
} derive(Eq)

///|
priv struct Group {
  parent : String
  manager : String
  phase : String
  attempt : String
  outcome : String
  model : String
} derive(Eq, Hash)

///|
priv struct Total {
  mut responses : Int64
  mut input : Int64
  mut cache_read : Int64
  mut cache_creation : Int64
  mut output : Int64
}

///|
priv struct CostGroup {
  parent : String
  currency : String
  kind : String
} derive(Eq, Hash)

///|
pub struct Report {
  priv since : String
  priv assignments : Array[Assignment]
  priv parents : Map[String, String]
  priv owners : Map[String, Set[Owner]]
  priv responses : Map[(String, String), Usage]
  priv conflicts : Set[(String, String)]
  priv mut missing : Int32
}

///|
fn string_value(obj : Map[String, Json], key : String) -> String {
  @records.string_field(obj, key)
}

///|
fn optional_string(obj : Map[String, Json], key : String) -> String raise {
  match obj.get(key) {
    None | Some(Null) => ""
    Some(String(s)) => s
    _ => fail("\{key} must be a string or null")
  }
}

///|
fn required_string(obj : Map[String, Json], key : String) -> String raise {
  let value = optional_string(obj, key)
  guard !value.is_empty() else { fail("\{key} must be a non-empty string") }
  value
}
