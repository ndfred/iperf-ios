#import "IPFTestRunner.h"
#import "IPFTestRunnerConfiguration.h"
#include <math.h>

#import "iperf_config.h"
#import "iperf_api.h"
#import "iperf.h"
#import "queue.h"

static __unsafe_unretained IPFTestRunner *s_currentTestRunner;

@interface IPFTestRunner ()

- (void)handleStatsCallback:(struct iperf_test *)test;

@end

static IPFTestRunnerStatus IPFTestRunnerStatusWithErrorState(IPFTestRunnerStatus status, IPFTestRunnerErrorState errorState)
{
  status.errorState = errorState;

  return status;
}

static IPFTestRunnerErrorState IPFTestRunnerErrorStateFromIPerfError(int error)
{
  switch (error) {
    case IENONE:
      return IPFTestRunnerErrorStateNoError;

    case IECONNECT:
      return IPFTestRunnerErrorStateCannotConnectToTheServer;

    case IEACCESSDENIED:
      return IPFTestRunnerErrorStateServerIsBusy;

    default:
      return IPFTestRunnerErrorStateUnknown + error;
  }
}

static void vc_reporter_callback(struct iperf_test *test)
{
  [s_currentTestRunner handleStatsCallback:test];
}

@implementation IPFTestRunner {
  IPFTestRunnerCallback _callback;
  struct iperf_test *_test;
}

- (id)initWithConfiguration:(IPFTestRunnerConfiguration *)configuration
{
  self = [super init];

  if (self) {
    _configuration = configuration;
  }

  return self;
}

- (void)dealloc
{
  NSAssert(s_currentTestRunner == nil && _callback == nil, @"Test should not be running");
}

- (void)startTest:(IPFTestRunnerCallback)callback
{
  IPFTestRunnerConfiguration *configuration = _configuration;
  IPFTestRunnerStatus status;
  struct iperf_test *test = iperf_new_test();
  NSString *streamFilePathTemplate = [NSTemporaryDirectory() stringByAppendingPathComponent:@"iperf3.XXXXXX"];
  IPFTestRunner *blockSelf = self;

  NSAssert([[NSThread currentThread] isMainThread], @"Tests need to run on the main thread");
  status.bandwidth = 0.0;
  status.running = NO;
  status.progress = 0.0;
  status.errorState = IPFTestRunnerErrorStateNoError;

  if (!test) {
    callback(IPFTestRunnerStatusWithErrorState(status, IPFTestRunnerErrorStateCouldntInitializeTest));
    return;
  }

  if (iperf_defaults(test) < 0) {
    // iPerf 3.22.1 frees partially created protocols on failure, but leaves
    // their list links behind. Clear them before freeing the test itself.
    SLIST_INIT(&test->protocols);
    iperf_free_test(test);
    callback(IPFTestRunnerStatusWithErrorState(status, IPFTestRunnerErrorStateCouldntInitializeTest));
    return;
  }

  if (configuration.type == IPFTestRunnerConfigurationTypeServer) {
    iperf_set_test_role(test, 's');
  } else {
    iperf_set_test_role(test, 'c');
    iperf_set_test_num_streams(test, (int)configuration.streams);

    if (configuration.type == IPFTestRunnerConfigurationTypeDownload) {
      iperf_set_test_reverse(test, 1);
    }
  }

  {
    char *hostname = (char *)[configuration.hostname cStringUsingEncoding:NSASCIIStringEncoding];

    if (hostname != NULL) {
      iperf_set_test_server_hostname(test, hostname);
    }
  }

  iperf_set_test_server_port(test, (int)configuration.port);
  iperf_set_test_duration(test, (int)configuration.duration);

  iperf_set_test_template(test, (char *)[streamFilePathTemplate cStringUsingEncoding:NSUTF8StringEncoding]);
  test->settings->connect_timeout = 3000;
  i_errno = IENONE;

  test->reporter_callback = vc_reporter_callback;
  _test = test;
  NSAssert(s_currentTestRunner == nil, @"Test is already running");
  s_currentTestRunner = self;
  NSAssert(_callback == nil, @"Test is already running");
  _callback = callback;

  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{

    if (configuration.type == IPFTestRunnerConfigurationTypeServer) {
      iperf_run_server(test);
    } else {
      iperf_run_client(test);
    }
    // Capture the global iPerf error before returning to the UI.
    int error = i_errno;

    dispatch_async(dispatch_get_main_queue(), ^{
      IPFTestRunnerStatus callbackStatus = status;
      IPFTestRunnerCallback callback = blockSelf->_callback;

      s_currentTestRunner = nil;
      blockSelf->_callback = nil;
      blockSelf->_test = NULL;
      callbackStatus.running = NO;
      callbackStatus.progress = 1.0;
      callbackStatus.errorState = IPFTestRunnerErrorStateFromIPerfError(error);
      iperf_free_test(test);
      callback(callbackStatus);
    });
  });
}

- (void)stopTest
{
  if (_test != NULL) {
    _test->done = 1;
  }
}

- (void)handleStatsCallback:(struct iperf_test *)test
{
  // Read iPerf-owned intervals and timers on its control thread, before they
  // can be replaced or destroyed. Only the value snapshot crosses to the UI.
  IPFTestRunnerStatus status = { .running = YES, .progress = 1.0 };
  struct iperf_stream *stream;
  double duration = 0.0;
  double bytes = 0.0;
  SLIST_FOREACH(stream, &test->streams, streams) {
    struct iperf_interval_results *interval = TAILQ_LAST(&stream->result->interval_results, irlisthead);
    if (!interval || interval->interval_duration <= 0.0) return;
    if (duration == 0.0) duration = interval->interval_duration;
    bytes += interval->bytes_transferred;
  }
  if (duration <= 0.0) return;
  status.bandwidth = bytes * 8.0 / duration / 1000000.0;
  if (!isfinite(status.bandwidth)) return;

  if (test->timer && test->stats_timer && test->timer->usecs > 0) {
    double total = (double)test->timer->usecs / SEC_TO_US;
    double elapsed = total - (test->timer->time.secs - test->stats_timer->time.secs) - 1.0;
    status.progress = MAX(0.0, MIN(1.0, elapsed / total));
  }
  dispatch_async(dispatch_get_main_queue(), ^{
    if (self->_callback) {
      self->_callback(status);
    }
  });
}

@end
