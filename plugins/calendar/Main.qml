pragma ComponentBehavior: Bound
import qs.api

// The month, under the date in the opened clock. The clock has the time, the
// day and the date already; this adds the days around it.
TimePlugin {
    id: root

    content: Month { plugin: root }
}
