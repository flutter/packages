// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:google_identity_services_web/loader.dart' as loader;
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:web/web.dart' as web;

import 'src/button_configuration.dart' show GSIButtonConfiguration;
import 'src/flexible_size_html_element_view.dart';
import 'src/gis_client.dart';

// Export the configuration types for the renderButton method.
export 'src/button_configuration.dart'
    show
        GSIButtonConfiguration,
        GSIButtonLogoAlignment,
        GSIButtonShape,
        GSIButtonSize,
        GSIButtonText,
        GSIButtonTheme,
        GSIButtonType;

/// The `name` of the meta-tag to define a ClientID in HTML.
const String clientIdMetaName = 'google-signin-client_id';

/// The selector used to find the meta-tag that defines a ClientID in HTML.
const String clientIdMetaSelector = 'meta[name=$clientIdMetaName]';

/// The attribute name that stores the Client ID in the meta-tag that defines a Client ID in HTML.
const String clientIdAttributeName = 'content';

/// The `name` of the meta-tag that defers loading the GIS SDK until
/// [GoogleSignInPlugin.init] is called.
///
/// Loading is only deferred when the `content` of the tag is `true`.
const String deferSdkMetaName = 'google-signin-defer-sdk';

/// The selector used to find the meta-tag that defers loading the GIS SDK.
const String deferSdkMetaSelector = 'meta[name=$deferSdkMetaName]';

/// Implementation of the google_sign_in plugin for Web.
class GoogleSignInPlugin extends GoogleSignInPlatform {
  /// Constructs the plugin immediately and begins initializing it in the
  /// background.
  ///
  /// If the page has a [deferSdkMetaName] meta-tag with `content="true"`, the
  /// GIS SDK is not loaded until [init] is called.
  ///
  /// For tests, the plugin can skip its loading process with [debugOverrideLoader],
  /// replace the function that loads the GIS SDK with [debugLoadWebSdk],
  /// and the implementation of the underlying GIS SDK client through [debugOverrideGisSdkClient].
  GoogleSignInPlugin({
    @visibleForTesting bool debugOverrideLoader = false,
    @visibleForTesting Future<void> Function()? debugLoadWebSdk,
    @visibleForTesting this._debugOverrideGisSdkClient,
    @visibleForTesting StreamController<AuthenticationEvent>? debugAuthenticationController,
  }) : _loadWebSdk = debugLoadWebSdk ?? loader.loadWebSdk,
       _authenticationController =
           debugAuthenticationController ?? StreamController<AuthenticationEvent>.broadcast() {
    autoDetectedClientId = web.document
        .querySelector(clientIdMetaSelector)
        ?.getAttribute(clientIdAttributeName);

    _registerButtonFactory();

    final deferSdkLoad =
        web.document.querySelector(deferSdkMetaSelector)?.getAttribute('content') == 'true';

    if (debugOverrideLoader) {
      _jsSdkLoadedFuture = Future<bool>.value(true);
    } else if (!deferSdkLoad) {
      _jsSdkLoadedFuture = _loadWebSdk();
    }
  }

  // Loads the GIS SDK.
  final Future<void> Function() _loadWebSdk;

  // A future that completes when the JS loader is done, or null if loading was
  // deferred and [init] hasn't been called yet.
  Future<void>? _jsSdkLoadedFuture;

  /// A completer used to track whether [init] has finished.
  final Completer<void> _initCalled = Completer<void>();

  /// A boolean flag to track if [init] has been called.
  ///
  /// This is used to prevent race conditions when [init] is called multiple
  /// times without awaiting.
  bool _isInitCalled = false;

  // A StreamController to communicate status changes from the GisSdkClient.
  final StreamController<AuthenticationEvent> _authenticationController;

  // The instance of [GisSdkClient] backing the plugin.
  // Using late final ensures it can only be set once and throws if accessed before initialization.
  late final GisSdkClient _gisSdkClient;

  // An optional override for the GisSdkClient, used for testing.
  final GisSdkClient? _debugOverrideGisSdkClient;

  /// A future that resolves when the plugin is fully initialized.
  ///
  /// This ensures that the SDK has been loaded, and that the `init` method
  /// has finished running.
  Future<void> get _initialized => _initCalled.future;

  /// Stores the client ID if it was set in a meta-tag of the page.
  @visibleForTesting
  late String? autoDetectedClientId;

  /// Factory method that initializes the plugin with [GoogleSignInPlatform].
  static void registerWith(Registrar registrar) {
    GoogleSignInPlatform.instance = GoogleSignInPlugin();
  }

  @override
  Future<void> init(InitParameters params) async {
    // Throw if init() is called more than once
    if (_isInitCalled) {
      throw StateError(
        'init() has already been called. Calling init() more than once results in undefined behavior.',
      );
    }
    _isInitCalled = true;

    final String? appClientId = params.clientId ?? autoDetectedClientId;
    assert(
      appClientId != null,
      'ClientID not set. Either set it on a '
      '<meta name="google-signin-client_id" content="CLIENT_ID" /> tag,'
      ' or pass clientId when initializing GoogleSignIn',
    );

    assert(params.serverClientId == null, 'serverClientId is not supported on Web.');

    await (_jsSdkLoadedFuture ??= _loadWebSdk());

    _gisSdkClient =
        _debugOverrideGisSdkClient ??
        GisSdkClient(
          clientId: appClientId!,
          nonce: params.nonce,
          hostedDomain: params.hostedDomain,
          authenticationController: _authenticationController,
          loggingEnabled: kDebugMode,
        );

    _initCalled.complete();
  }

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) {
    _initialized.then((void value) {
      _gisSdkClient.requestOneTap();
    });
    // One tap does not necessarily return immediately, and may never return,
    // so clients should not await it. Return null to signal that.
    return null;
  }

  @override
  bool supportsAuthenticate() => false;

  @override
  bool authorizationRequiresUserInteraction() => true;

  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) async {
    throw UnimplementedError(
      'authenticate is not supported on the web. '
      'Instead, use renderButton to create a sign-in widget.',
    );
  }

  @override
  Future<void> signOut(SignOutParams params) async {
    await _initialized;

    await _gisSdkClient.signOut();
  }

  @override
  Future<void> disconnect(DisconnectParams params) async {
    await _initialized;

    await _gisSdkClient.disconnect();
  }

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async {
    await _initialized;
    _validateScopes(params.request.scopes);

    final String? token = await _gisSdkClient.requestScopes(
      params.request.scopes,
      promptIfUnauthorized: params.request.promptIfUnauthorized,
      userHint: params.request.userId,
    );
    return token == null ? null : ClientAuthorizationTokenData(accessToken: token);
  }

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async {
    await _initialized;
    _validateScopes(params.request.scopes);

    // There is no way to know whether the flow will prompt in advance, so
    // always return null if prompting isn't allowed.
    if (!params.request.promptIfUnauthorized) {
      return null;
    }

    final String? code = await _gisSdkClient.requestServerAuthCode(params.request);
    return code == null ? null : ServerAuthorizationTokenData(serverAuthCode: code);
  }

  void _validateScopes(List<String> scopes) {
    // Scope lists are space-delimited in the underlying implementation, so
    // scopes must not contain any spaces.
    // https://developers.google.com/identity/protocols/oauth2/javascript-implicit-flow#redirecting
    assert(
      !scopes.any((String scope) => scope.contains(' ')),
      "OAuth 2.0 Scopes for Google APIs can't contain spaces. "
      'Check https://developers.google.com/identity/protocols/googlescopes '
      'for a list of valid OAuth 2.0 scopes.',
    );
  }

  @override
  Future<void> clearAuthorizationToken(ClearAuthorizationTokenParams params) async {
    await _initialized;
    return _gisSdkClient.clearAuthorizationToken(params.accessToken);
  }

  @override
  Stream<AuthenticationEvent> get authenticationEvents => _authenticationController.stream;

  // --------

  // Register a factory for the Button HtmlElementView.
  void _registerButtonFactory() {
    ui_web.platformViewRegistry.registerViewFactory('gsi_login_button', (int viewId) {
      final web.Element element = web.document.createElement('div');
      element.setAttribute(
        'style',
        'width: 100%; height: 100%; overflow: hidden; display: flex; flex-wrap: wrap; align-content: center; justify-content: center;',
      );
      element.id = 'sign_in_button_$viewId';
      return element;
    });
  }

  /// Render the GSI button web experience.
  Widget renderButton({GSIButtonConfiguration? configuration}) {
    final GSIButtonConfiguration config = configuration ?? GSIButtonConfiguration();
    return FutureBuilder<void>(
      key: Key(config.hashCode.toString()),
      future: _initialized,
      builder: (BuildContext context, AsyncSnapshot<void> snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return FlexHtmlElementView(
            viewType: 'gsi_login_button',
            onElementCreated: (Object element) {
              _gisSdkClient.renderButton(element, config);
            },
          );
        }
        return const Text('Getting ready');
      },
    );
  }
}
