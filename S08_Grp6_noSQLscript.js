use bc2402project

// Cleaning //
db.customer_support.aggregate([
    {
        $addFields: {
            cleaned_category: {
                $cond: [
                    {
                        $and: [
                            { $eq: ["$category", { $toUpper: "$category" }] }, // Uppercase check
                            { $lte: [{ $strLenCP: "$category" }, 20] },        // Length check (20 characters)
                            { $not: [{ $regexMatch: { input: "$category", regex: / |,|%|\./ } }] } // No spaces, commas, %, or periods
                        ]
                    },
                    "$category", // If conditions are met, assign category to cleaned_category
                    null         // Otherwise, assign null
                ]
            }
        }
    },
    // Filter out records where cleaned_category is null
    { $match: { cleaned_category: { $ne: null } } },
    // Store results in a new collection
    { $merge: { into: "cleaned_customer_support", whenMatched: "replace" } }
]);

// Question 1 // (Elsen)
db.cleaned_customer_support.aggregate([
    {
        $group: {
            _id: "$cleaned_category"
        }
    },
    { $count: "unique_category_count" }
]);

// Question 2 // (Long)
db.cleaned_customer_support.aggregate([
    {
        $group: {
            _id: "$cleaned_category",
            colloquial_count: {
                $sum: {
                    $cond: [{ $regexMatch: { input: "$flags", regex: "Q" } }, 1, 0]
                }
            },
            offensive_count: {
                $sum: {
                    $cond: [{ $regexMatch: { input: "$flags", regex: "W" } }, 1, 0]
                }
            }
        }
    },
    {
        $project: {
            category: "$_id",
            colloquial_count: 1,
            offensive_count: 1,
            _id: 0
        }
    }
]);


// Question 3 // (Keith)
db.flight_delay.aggregate([
    {
        $group:
        {
            _id: "$Airline",
            Cancellations: {
                $sum: {
                    $cond: [{ $eq: ["$Cancelled", 1] }, 1, 0]
                }
            },
            Delays: {
                $sum: {
                    $cond: [{ $gt: ["$LateAircraftDelay", 0] }, 1, 0]



                }
            }
        }
    }
])

    // After considerable attempts, I am unable to seperate or use $merge to prevent the sum of Delays
    ;


// Question 4 // (Changyu)
db.flight_delay.aggregate([
    {
        $addFields: {
            date_converted: {
                $dateFromString: {
                    dateString: "$Date",
                    format: "%d-%m-%Y"
                }
            }
        }
    },
    {
        $group: {
            _id: null,
            FirstDate: { $min: "$date_converted" },
            LastDate: { $max: "$date_converted" }
        }
    },
    {
        $project: {
            _id: 0,
            FirstDate: 1,
            LastDate: 1
        }
    }
]);

db.flight_delay.aggregate([
    // Convert Date to a usable format and filter for delayed flights //
    {
        $addFields: {
            date_converted: {
                $dateFromString: {
                    dateString: "$Date",
                    format: "%d-%m-%Y"
                }
            }
        }
    },
    // Extract Month and define Route, and filter for delays //
    {
        $addFields: {
            Month: { $dateToString: { format: "%Y-%m", date: "$date_converted" } },
            Route: { $concat: ["$Origin", " - ", "$Dest"] }
        }
    },
    {
        $match: {
            $or: [ { ArrDelay: { $gt: 0 } }, { DepDelay: { $gt: 0 } } ]
        }
    },
    // Group by Month and Route, count delays //
    {
        $group: {
            _id: { Month: "$Month", Route: "$Route" },
            DelayCount: { $sum: 1 }
        }
    },
    // For each month, find the route with the maximum delay count //
    {
        $sort: { "_id.Month": 1, "DelayCount": -1 } // Sort by Month, then by DelayCount (descending)
    },
    {
        $group: {
            _id: "$_id.Month",
            Route: { $first: "$_id.Route" },
            MaxDelayCount: { $first: "$DelayCount" }
        }
    },
    // Sort by Month for easy reading //
    {
        $sort: { "_id": 1 }
    },
    {
        $project: {
            Month: "$_id",
            Route: 1,
            MaxDelayCount: 1,
            _id: 0
        }
    }
]);

// Question 5 // (Isabelle)
db.sia_stock.aggregate([
    {
        $addFields: {
            date_converted: {
                $dateFromString: { dateString: "$StockDate", format: "%m/%d/%Y" }
            }
        }
    },
    {
        $match: {
            $expr: { $eq: [{ $year: "$date_converted" }, 2023] }
        }
    },
    {
        $addFields: {
            Quarter: { $ceil: { $divide: [{ $month: "$date_converted" }, 3] } }
        }
    },
    {
        $group: {
            _id: "$Quarter",
            MaxHigh: { $max: "$High" },
            MinLow: { $min: "$Low" },
            AvgPrice: { $avg: "$Price" }
        }
    },
    {
        $sort: { "_id": 1 }
    },
    {
        $merge: { into: "quarterly_data_2023", whenMatched: "replace" }
    }
]);

db.quarterly_data_2023.aggregate([
    { $sort: { _id: 1 } }, // Sort by Quarter in ascending order //
    {
        $setWindowFields: {
            partitionBy: null,
            sortBy: { _id: 1 },
            output: {
                PrevMaxHigh: { $shift: { output: "$MaxHigh", by: -1 } },
                PrevMinLow: { $shift: { output: "$MinLow", by: -1 } }
            }
        }
    },
    {
        $addFields: {
            QoQChangeHigh: {
                $cond: {
                    if: { $ne: ["$PrevMaxHigh", null] },
                    then: { $round: [{ $multiply: [{ $divide: [{ $subtract: ["$MaxHigh", "$PrevMaxHigh"] }, "$PrevMaxHigh"] }, 100] }, 2] },
                    else: null
                }
            },
            QoQChangeLow: {
                $cond: {
                    if: { $ne: ["$PrevMinLow", null] },
                    then: { $round: [{ $multiply: [{ $divide: [{ $subtract: ["$MinLow", "$PrevMinLow"] }, "$PrevMinLow"] }, 100] }, 2] },
                    else: null
                }
            }
        }
    },
    {
        $project: {
            Quarter: "$_id",
            MaxHigh: 1,
            MinLow: 1,
            AvgPrice: 1,
            QoQChangeHigh: 1,
            QoQChangeLow: 1,
            _id: 0
        }
    }
]);

// Question 6 // (Isabelle)
db.customer_booking.aggregate([
    // Group by sales_channel and route to calculate averages //
    {
        $group: {
            _id: { sales_channel: "$sales_channel", route: "$route" },
            avg_length_of_stay: { $avg: "$length_of_stay" },
            avg_wants_extra_baggage: { $avg: "$wants_extra_baggage" },
            avg_wants_preferred_seat: { $avg: "$wants_preferred_seat" },
            avg_wants_in_flight_meals: { $avg: "$wants_in_flight_meals" },
            avg_flight_hour: { $avg: "$flight_hour" }
        }
    },
    // Calculate the ratios, handling division by zero //
    {
        $addFields: {
            avg_length_of_stay_per_flight_hour: {
                $cond: {
                    if: { $ne: ["$avg_flight_hour", 0] },
                    then: { $divide: ["$avg_length_of_stay", "$avg_flight_hour"] },
                    else: null
                }
            },
            avg_extra_baggage_per_flight_hour: {
                $cond: {
                    if: { $ne: ["$avg_flight_hour", 0] },
                    then: { $divide: ["$avg_wants_extra_baggage", "$avg_flight_hour"] },
                    else: null
                }
            },
            avg_preferred_seat_per_flight_hour: {
                $cond: {
                    if: { $ne: ["$avg_flight_hour", 0] },
                    then: { $divide: ["$avg_wants_preferred_seat", "$avg_flight_hour"] },
                    else: null
                }
            },
            avg_in_flight_meals_per_flight_hour: {
                $cond: {
                    if: { $ne: ["$avg_flight_hour", 0] },
                    then: { $divide: ["$avg_wants_in_flight_meals", "$avg_flight_hour"] },
                    else: null
                }
            }
        }
    },
    // Project the final output format with necessary fields //
    {
        $project: {
            sales_channel: "$_id.sales_channel",
            route: "$_id.route",
            avg_length_of_stay_per_flight_hour: 1,
            avg_extra_baggage_per_flight_hour: 1,
            avg_preferred_seat_per_flight_hour: 1,
            avg_in_flight_meals_per_flight_hour: 1,
            _id: 0
        }
    },
    // Sort by route alphabetically //
    {
        $sort: { route: 1 }
    }
]);

// PART 2 APPROACH 1 //
db.customer_booking.aggregate([
  {
    $group: {
      _id: { sales_channel: "$sales_channel", route: "$route" },
      avg_length_of_stay: { $avg: "$length_of_stay" },
      avg_wants_extra_baggage: { $avg: "$wants_extra_baggage" },
      avg_wants_preferred_seat: { $avg: "$wants_preferred_seat" },
      avg_wants_in_flight_meals: { $avg: "$wants_in_flight_meals" },
      avg_flight_hour: { $avg: "$flight_hour" }
    }
  },
  {
    $addFields: {
      avg_length_of_stay_per_flight_hour: {
        $cond: {
          if: { $eq: ["$avg_flight_hour", 0] },
          then: null,
          else: { $divide: ["$avg_length_of_stay", "$avg_flight_hour"] }
        }
      },
      avg_extra_baggage_per_flight_hour: {
        $cond: {
          if: { $eq: ["$avg_flight_hour", 0] },
          then: null,
          else: { $divide: ["$avg_wants_extra_baggage", "$avg_flight_hour"] }
        }
      },
      avg_preferred_seat_per_flight_hour: {
        $cond: {
          if: { $eq: ["$avg_flight_hour", 0] },
          then: null,
          else: { $divide: ["$avg_wants_preferred_seat", "$avg_flight_hour"] }
        }
      },
      avg_in_flight_meals_per_flight_hour: {
        $cond: {
          if: { $eq: ["$avg_flight_hour", 0] },
          then: null,
          else: { $divide: ["$avg_wants_in_flight_meals", "$avg_flight_hour"] }
        }
      }
    }
  },
  {
    $match: {
      $or: [
        { avg_length_of_stay_per_flight_hour: { $gt: 10 } },
        { avg_extra_baggage_per_flight_hour: { $gt: 0.5 } },
        { avg_preferred_seat_per_flight_hour: { $gt: 0.3 } },
        { avg_in_flight_meals_per_flight_hour: { $gt: 0.3 } }
      ]
    }
  },
  {
    $sort: { avg_length_of_stay_per_flight_hour: -1 }
  }
]);


// PART 2 APPROACH 2 //
db.customer_booking.aggregate([
    // Add a field to categorize flights based on flight hours //
    {
        $addFields: {
            flight_length_category: {
                $switch: {
                    branches: [
                        { case: { $lte: ["$flight_hour", 2] }, then: "Short" },
                        { case: { $and: [{ $gt: ["$flight_hour", 2] }, { $lte: ["$flight_hour", 5] }] }, then: "Medium" }
                    ],
                    default: "Long"
                }
            }
        }
    },
    // Group by flight length category //
    {
        $group: {
            _id: "$flight_length_category",
            avg_length_of_stay_per_flight_hour: {
                $avg: {
                    $cond: {
                        if: { $ne: ["$flight_hour", 0] },
                        then: { $divide: ["$length_of_stay", "$flight_hour"] },
                        else: null
                    }
                }
            },
            avg_extra_baggage_per_flight_hour: {
                $avg: {
                    $cond: {
                        if: { $ne: ["$flight_hour", 0] },
                        then: { $divide: ["$wants_extra_baggage", "$flight_hour"] },
                        else: null
                    }
                }
            },
            avg_preferred_seat_per_flight_hour: {
                $avg: {
                    $cond: {
                        if: { $ne: ["$flight_hour", 0] },
                        then: { $divide: ["$wants_preferred_seat", "$flight_hour"] },
                        else: null
                    }
                }
            },
            avg_in_flight_meals_per_flight_hour: {
                $avg: {
                    $cond: {
                        if: { $ne: ["$flight_hour", 0] },
                        then: { $divide: ["$wants_in_flight_meals", "$flight_hour"] },
                        else: null
                    }
                }
            }
        }
    },
    // Project the output fields in a readable format //
    {
        $project: {
            flight_length_category: "$_id",
            avg_length_of_stay_per_flight_hour: 1,
            avg_extra_baggage_per_flight_hour: 1,
            avg_preferred_seat_per_flight_hour: 1,
            avg_in_flight_meals_per_flight_hour: 1,
            _id: 0
        }
    }
]);

// Question 7 // (Changyu)
db.airlines_reviews.aggregate([
    // Extract month and construct the full date string with four-digit year //
    {
        $addFields: {
            month: { $substr: ["$MonthFlown", 0, 3] },
            year: { $substr: ["$MonthFlown", 4, 2] },
            full_date_string: {
                $concat: [
                    "20", { $substr: ["$MonthFlown", 4, 2] }, // Prefix "20" to make year four digits
                    "-", { $substr: ["$MonthFlown", 0, 3] }, "-01" // Append day "01" for a complete date string
                ]
            }
        }
    },
    {
        $addFields: {
            month_flown_date: {
                $dateFromString: {
                    dateString: "$full_date_string",
                    format: "%Y-%b-%d"
                }
            }
        }
    },

    // Classify as "Seasonal" or "Non-Seasonal" based on month //
    {
        $addFields: {
            period: {
                $cond: {
                    if: {
                        $and: [
                            { $gte: [{ $month: "$month_flown_date" }, 6] },
                            { $lte: [{ $month: "$month_flown_date" }, 9] }
                        ]
                    },
                    then: "Seasonal",
                    else: "Non-Seasonal"
                }
            }
        }
    },

    // Group by Airline, Class, and Period to calculate averages //
    {
        $group: {
            _id: {
                airline: "$Airline",
                class: "$Class",
                period: "$period"
            },
            avg_seat_comfort: { $avg: "$SeatComfort" },
            avg_food_beverages: { $avg: "$FoodnBeverages" },
            avg_inflight_entertainment: { $avg: "$InflightEntertainment" },
            avg_value_for_money: { $avg: "$ValueForMoney" },
            avg_overall_rating: { $avg: "$OverallRating" }
        }
    },

    // Sort by Airline, Class, and Period for final output //
    {
        $sort: {
            "_id.airline": 1,
            "_id.class": 1,
            "_id.period": 1
        }
    },

    // Project the output fields for readability //
    {
        $project: {
            Airline: "$_id.airline",
            Class: "$_id.class",
            Period: "$_id.period",
            avg_seat_comfort: 1,
            avg_food_beverages: 1,
            avg_inflight_entertainment: 1,
            avg_value_for_money: 1,
            avg_overall_rating: 1,
            _id: 0
        }
    }
]);


// Question 8 // (Long)
db.airlines_reviews.aggregate([
  // Filter Negative and "Not Recommended" Reviews //
  {
    $match: {
      $and: [
        {
          $or: [
            { Reviews: { $regex: /bad|poor|uncomfortable|delayed|rude|cancel|baggage|luggage|boarding|clean|check-in|entertainment|communication|dirty|discomfort|reclined|space|refund|handling|horrible|crew|service|menu|welcome|knee|credits|over|lost/i } },
            { SeatComfort: { $lte: 3 } },
            { StaffService: { $lte: 3 } },
            { ValueForMoney: { $lte: 3 } }
          ]
        },
        { Recommended: "no" }
      ]
    }
  },

  // Normalize and Tokenize Reviews //
  {
    $project: {
      Airline: 1,
      TypeofTraveller: 1,
      tokenizedWords: {
        $map: {
          input: { $split: [{ $toLower: "$Reviews" }, " "] },
          as: "word",
          in: {
            $trim: { input: "$$word", chars: ".,!?()[]" }
          }
        }
      }
    }
  },

  // Generate Tri-grams //
  {
    $project: {
      Airline: 1,
      TypeofTraveller: 1,
      tri_grams: {
        $reduce: {
          input: { $range: [0, { $subtract: [{ $size: "$tokenizedWords" }, 2] }] },
          initialValue: [],
          in: {
            $concatArrays: [
              "$$value",
              [{
                $concat: [
                  { $arrayElemAt: ["$tokenizedWords", "$$this"] },
                  " ",
                  { $arrayElemAt: ["$tokenizedWords", { $add: ["$$this", 1] }] },
                  " ",
                  { $arrayElemAt: ["$tokenizedWords", { $add: ["$$this", 2] }] }
                ]
              }]
            ]
          }
        }
      }
    }
  },

  // Count Tri-gram Frequencies //
  { $unwind: "$tri_grams" },
  {
    $group: {
      _id: {
        Airline: "$Airline",
        TypeofTraveller: "$TypeofTraveller",
        tri_gram: "$tri_grams"
      },
      frequency: { $sum: 1 }
    }
  },

  // Filter Out Generic Words //
  {
    $match: {
      "_id.tri_gram": {
        $not: { // I added more filtering words for noSQL //
          $regex: /\b(the|and|a|is|i|flight|from|to|at|on|by|seat|connection|ticket|with|for|of|in|out|up|we|was|it|had|an|as|this|that|or|but)\b/i
        }
      }
    }
  },

  // Categorize Issues //
  {
    $addFields: {
      CategorizedIssue: {
        $switch: {
          branches: [ // The combination of keywords used to match are slightly different. I wanted to test a broader match //
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /delayed/ } }, then: "flight delayed" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /canceled/ } }, then: "flight canceled" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /baggage|luggage/ } }, then: "baggage issues" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /rude|staff/ } }, then: "staff behavior" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /food|meal|menu/ } }, then: "dining and amenities" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /discomfort|space|knee/ } }, then: "seating and comfort" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /crew|service|horrible/ } }, then: "crew and service quality" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /refund|credits/ } }, then: "refunds and compensation" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /handling|let down/ } }, then: "handling and support" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /welcome/ } }, then: "hospitality and welcome" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /entertainment/ } }, then: "inflight entertainment" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /clean|dirty/ } }, then: "cleanliness issues" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /check-in/ } }, then: "check-in experience" },
            { case: { $regexMatch: { input: "$_id.tri_gram", regex: /communication/ } }, then: "delayed communication" }
          ],
          default: null
        }
      }
    }
  },

  // Remove Null Issues //
  { $match: { CategorizedIssue: { $ne: null } } },

  // Summarize and Rank Issues //
  {
    $group: {
      _id: { Airline: "$_id.Airline", TypeofTraveller: "$_id.TypeofTraveller", CategorizedIssue: "$CategorizedIssue" },
      frequency: { $sum: "$frequency" }
    }
  },
  { $sort: { "_id.Airline": 1, "_id.TypeofTraveller": 1, frequency: -1 } },

  // Limit Results to Top 5 Issues //
  {
    $group: {
      _id: { Airline: "$_id.Airline", TypeofTraveller: "$_id.TypeofTraveller" },
      TopIssues: { $push: { CategorizedIssue: "$_id.CategorizedIssue", frequency: "$frequency" } }
    }
  },
  {
    $project: {
      Airline: "$_id.Airline",
      TypeofTraveller: "$_id.TypeofTraveller",
      TopIssues: { $slice: ["$TopIssues", 5] }
    }
  },

  // Final Sort by Airline and Traveler Type //
  { $sort: { "Airline": 1, "TypeofTraveller": 1 } }
]);


// Question 9 // (Keith)
// Pre Covid All Travellers & Classes combined //
db.airlines_reviews.aggregate([
    {
        $addFields: {
            YearFlown: {
                $year: {
                    $dateFromString: {
                        dateString: {
                            $concat: [
                                "01-",
                                { $substr: ["$MonthFlown", 0, 3] },
                                "-20",
                                { $substr: ["$MonthFlown", 4, 2] }
                            ]
                        },
                        format: "%d-%b-%Y"
                    }
                }
            }
        }
    },
    {
        $match: {
            YearFlown: { $lt: 2020 },
            Verified: { $regex: /^TRUE$/, $options: "i" },
            Airline: "Singapore Airlines"
        }
    },
    {
        $group: {
            _id: 'Overall Data Pre-Covid',
            AverageSeatComfort: { $avg: "$SeatComfort" },
            AverageStaffService: { $avg: "$StaffService" },
            AverageFoodAndBeverages: { $avg: "$FoodnBeverages" },
            AverageInflightEntertainment: { $avg: "$InflightEntertainment" },
            AverageValueForMoney: { $avg: "$ValueForMoney" },
            AverageOverallRating: { $avg: "$OverallRating" },
            RecommendationPercentage: {
                $avg: {
                    $cond: [{ $eq: [{ $trim: { input: "$Recommended" } }, "yes"] }, 1, 0]
                }
            },
            TotalRespondents: { $sum: 1 }
        }
    }
]);

// Pre Covid by Traveller Type and Class //
db.airlines_reviews.aggregate([
    {
        $addFields: {
            YearFlown: {
                $year: {
                    $dateFromString: {
                        dateString: {
                            $concat: [
                                "01-",
                                { $substr: ["$MonthFlown", 0, 3] },
                                "-20",
                                { $substr: ["$MonthFlown", 4, 2] }
                            ]
                        },
                        format: "%d-%b-%Y"
                    }
                }
            }
        }
    },
    {
        $match: {
            YearFlown: { $lt: 2020 },
            Verified: { $regex: /^TRUE$/, $options: "i" },
            Airline: "Singapore Airlines"
        }
    },
    {
        $group: {
            _id: { TypeofTraveller: "$TypeofTraveller", Class: "$Class" },
            AverageSeatComfort: { $avg: "$SeatComfort" },
            AverageStaffService: { $avg: "$StaffService" },
            AverageFoodAndBeverages: { $avg: "$FoodnBeverages" },
            AverageInflightEntertainment: { $avg: "$InflightEntertainment" },
            AverageValueForMoney: { $avg: "$ValueForMoney" },
            AverageOverallRating: { $avg: "$OverallRating" },
            RecommendationPercentage: {
                $avg: {
                    $cond: [{ $eq: [{ $trim: { input: "$Recommended" } }, "yes"] }, 1, 0]
                }
            },
            TotalRespondents: { $sum: 1 }
        }
    },
    { $sort: { "_id.TypeofTraveller": 1 } }
]);

// Post Covid All Travellers & Classes combined //
db.airlines_reviews.aggregate([
    {
        $addFields: {
            YearFlown: {
                $year: {
                    $dateFromString: {
                        dateString: {
                            $concat: [
                                "01-",
                                { $substr: ["$MonthFlown", 0, 3] },
                                "-20",
                                { $substr: ["$MonthFlown", 4, 2] }
                            ]
                        },
                        format: "%d-%b-%Y"
                    }
                }
            }
        }
    },
    {
        $match: {
            YearFlown: { $gte: 2023 },
            MonthFlown: { $ne: "Jan-23" },
            Verified: { $regex: /^TRUE$/, $options: "i" },
            Airline: "Singapore Airlines"
        }
    },
    {
        $group: {
            _id: 'Overall Data Post Covid',
            AverageSeatComfort: { $avg: "$SeatComfort" },
            AverageStaffService: { $avg: "$StaffService" },
            AverageFoodAndBeverages: { $avg: "$FoodnBeverages" },
            AverageInflightEntertainment: { $avg: "$InflightEntertainment" },
            AverageValueForMoney: { $avg: "$ValueForMoney" },
            AverageOverallRating: { $avg: "$OverallRating" },
            RecommendationPercentage: {
                $avg: {
                    $cond: [{ $eq: [{ $trim: { input: "$Recommended" } }, "yes"] }, 1, 0]
                }
            },
            TotalRespondents: { $sum: 1 }
        }
    }
]);

// Post Covid by Traveller Type and Class //
db.airlines_reviews.aggregate([
    {
        $addFields: {
            YearFlown: {
                $year: {
                    $dateFromString: {
                        dateString: {
                            $concat: [
                                "01-",
                                { $substr: ["$MonthFlown", 0, 3] },
                                "-20",
                                { $substr: ["$MonthFlown", 4, 2] }
                            ]
                        },
                        format: "%d-%b-%Y"
                    }
                }
            }
        }
    },
    {
        $match: {
            YearFlown: { $gte: 2023 },
            MonthFlown: { $ne: "Jan-23" },
            Verified: { $regex: /^TRUE$/, $options: "i" },
            Airline: "Singapore Airlines"
        }
    },
    {
        $group: {
            _id: { TypeofTraveller: "$TypeofTraveller", Class: "$Class" },
            AverageSeatComfort: { $avg: "$SeatComfort" },
            AverageStaffService: { $avg: "$StaffService" },
            AverageFoodAndBeverages: { $avg: "$FoodnBeverages" },
            AverageInflightEntertainment: { $avg: "$InflightEntertainment" },
            AverageValueForMoney: { $avg: "$ValueForMoney" },
            AverageOverallRating: { $avg: "$OverallRating" },
            RecommendationPercentage: {
                $avg: {
                    $cond: [{ $eq: [{ $trim: { input: "$Recommended" } }, "yes"] }, 1, 0]
                }
            },
            TotalRespondents: { $sum: 1 }
        }
    },
    { $sort: { "_id.TypeofTraveller": 1 } }
]);

// Question 10 // (Elsen)

// NoSQL: Find reviews with OverallRating greater than 8
db.airlines_reviews.find({ "OverallRating": { $gt: 8 } }).pretty();

// NoSQL: Count the number of recommended reviews
db.airlines_reviews.countDocuments({ "Recommended": "yes" });

// NoSQL: Aggregate the average OverallRating by Class
db.airlines_reviews.aggregate([
  { $group: { _id: "$Class", avgOverallRating: { $avg: "$OverallRating" }, count: { $sum: 1 } } },
  { $sort: { avgOverallRating: -1 } }
]);

// NoSQL: Aggregate the average departure delay by airline
db.flight_delay.aggregate([
  { $group: { _id: "$Airline", avgDepDelay: { $avg: "$DepDelay" }, count: { $sum: 1 } } },
  { $sort: { avgDepDelay: -1 } }
]);

// NoSQL: Aggregate the most frequent customer support intents
db.customer_support.aggregate([
  { $group: { _id: "$intent", count: { $sum: 1 } } },
  { $sort: { count: -1 } }
]);

