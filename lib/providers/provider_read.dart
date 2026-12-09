import 'package:flutter_riverpod/misc.dart';

/// Reads a provider's value, as both `Ref.read` and `WidgetRef.read` do,
/// so an action runs from a widget or from a provider, the providers layer
/// depending on no widget type.
typedef ProviderRead = T Function<T>(ProviderListenable<T> provider);
