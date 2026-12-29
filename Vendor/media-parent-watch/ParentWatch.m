#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <unistd.h>

// The kernel closes the app's end of our stdin pipe even when the app crashes, so end-of-file means we are orphaned.
// _exit is deliberate: a SIGTERM that arrives before the adapter's run loop starts would be lost.
__attribute__((constructor)) static void exitWhenParentCloses(void) {
    if (getenv("TAHITI_EXIT_ON_STDIN_EOF") == NULL) {
        return;
    }
    static dispatch_source_t source;
    source = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, STDIN_FILENO, 0,
                                    dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_event_handler(source, ^{
      char buffer[64];
      if (read(STDIN_FILENO, buffer, sizeof(buffer)) <= 0) {
          _exit(0);
      }
    });
    dispatch_resume(source);
}
