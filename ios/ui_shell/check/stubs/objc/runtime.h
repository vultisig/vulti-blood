// NOT Apple's (Foundation.h here says what that proves).
#pragma once
#include <Foundation/Foundation.h>
typedef enum { OBJC_ASSOCIATION_RETAIN_NONATOMIC = 1 } objc_AssociationPolicy;
id objc_getAssociatedObject(id o, const void *k);
void objc_setAssociatedObject(id o, const void *k, id v, objc_AssociationPolicy p);
