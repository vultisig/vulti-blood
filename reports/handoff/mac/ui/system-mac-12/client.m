// Stands where Safari's extension would be: finds the group's folder as the extension does, says what is in it, asks the app's socket one harmless thing. "clean" takes the folder's own files away.
#import <Foundation/Foundation.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/stat.h>
int main(int c,char**v){ @autoreleasepool{ NSFileManager*f=NSFileManager.defaultManager; NSURL*u=[f containerURLForSecurityApplicationGroupIdentifier:@"243DQ8379V.org.vulti.blood.stuck.shared"]; if(!u){puts("no group");return 1;}
 printf("folder %s\n",[u.path stringByReplacingOccurrencesOfString:NSHomeDirectory() withString:@"HOME"].UTF8String); for(NSString*n in [f contentsOfDirectoryAtPath:u.path error:nil]) printf("  has %s\n",n.UTF8String);
 if(c>1&&!strcmp(v[1],"clean")){ for(NSString*n in [f contentsOfDirectoryAtPath:u.path error:nil]) if(![n hasPrefix:@"."]) [f removeItemAtPath:[u.path stringByAppendingPathComponent:n] error:nil]; NSError*e=nil; BOOL k=[f removeItemAtPath:u.path error:&e]; printf("removed %d %s\n",k,e.localizedFailureReason.UTF8String?:""); return 0; }
 const char*p=[u.path stringByAppendingPathComponent:@"safari.sock"].fileSystemRepresentation; struct stat s; if(lstat(p,&s)){puts("no safari.sock");return 2;} printf("safari.sock mode %o socket %d\n",s.st_mode&07777,S_ISSOCK(s.st_mode));
 struct sockaddr_un a={.sun_family=AF_UNIX}; strlcpy(a.sun_path,p,sizeof a.sun_path); int d=socket(AF_UNIX,SOCK_STREAM,0); struct timeval t={5,0}; setsockopt(d,SOL_SOCKET,SO_RCVTIMEO,&t,sizeof t); if(connect(d,(void*)&a,sizeof a)){perror("connect");return 3;}
 const char*m="{\"type\":\"status\"}"; uint32_t n=(uint32_t)strlen(m); write(d,&n,4); write(d,m,n); char b[4096]; ssize_t g=read(d,b,sizeof b-1); if(g<=4){ printf("no answer (%zd)\n",g); return 4;} b[g]=0; printf("answer: %s\n",b+4); return 0; } }
