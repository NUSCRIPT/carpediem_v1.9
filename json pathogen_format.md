{
  "pcr": {
    // list of detected viruses, optional
    ?"virus": string[],
    // list of detected bacteria, optional
    ?"bacteria": string[],
    // list of detected resistance markers, optional
    ?"resistance": string[],
    // PCR testing performed or not
    "performed": boolean,
    // list of PCR tests performed
    "tests": string[]
  },
  "culture": {
    // Culture testing performed or not
    "performed": boolean,
    // list of bacteria objects
    "organisms": <bacteria>[]
  }
  // list of fungus objects
  "fungal": {
    // Culture testing performed or not
    "performed": boolean,
    // list of bacteria objects
    "organisms": <fungus>[]
  }
}

bacteria = {
  "name": string,
  // number of colony-forming units
  "cfu": int,
  // comma-separated list of resistance markers or `false`, or `'not-tested'`
  "resistance": false | string
}

fungus = {
  "name": string,
  // text representation of quantity: rare, few, moderate, many; or `NA` for `not available`
  "quantity": string
}